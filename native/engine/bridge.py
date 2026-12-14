"""One operation per subprocess, newline-delimited JSON over anonymous pipes."""
import contextlib
import io
import json
import os
from pathlib import Path
import re
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
import certifi
os.environ.setdefault('SSL_CERT_FILE', certifi.where())
from compendium import cli, ideas, entries, book
from compendium.api import API
from compendium.storage import read, save, lock

OUT = sys.stdout

def emit(kind, **data):
    OUT.write(json.dumps(dict(type=kind, **data),ensure_ascii=False)+'\n');OUT.flush()

class Log(io.TextIOBase):
    def __init__(self,key): self.buffer='';self.key=key
    def write(self,text):
        self.buffer+=text
        while '\n' in self.buffer:
            line,self.buffer=self.buffer.split('\n',1)
            if line.strip(): emit('log',message=line.replace(self.key,'[redacted]') if self.key else line)
        return len(text)
    def flush(self): pass

def snapshot(project):
    config=read(project/'config.json')
    planned=cli.load_ideas(project) if (project/'ideas.json').exists() else []
    items=[]
    for idea in planned:
        item=dict(idea,status='Pending',body='',summary='',sources=[],error='')
        path=project/'entries'/(idea['id']+'.json')
        if path.exists():
            article=read(path);item.update(status='Ready',summary=article['summary'],sources=article['sources'])
            item['body']='\n\n'.join(p['text']+' ['+', '.join(map(str,p['source_ids']))+']' for p in article['paragraphs'])
        elif (project/'errors'/(idea['id']+'.json')).exists():
            item.update(status='Skipped',error=read(project/'errors'/(idea['id']+'.json')).get('error',''))
        items.append(item)
    intro=read(project/'preface.json') if (project/'preface.json').exists() else {}
    return dict(path=str(project),config=config,items=items,preface='\n\n'.join(intro.get('paragraphs',[])))

def execute(req):
    action=req['action']; key=req.get('key','');provider='OpenAI'
    if req.get('provider', 'OpenAI') != 'OpenAI':
        raise ValueError('The native app supports OpenAI only. Reopen the project and enter an OpenAI key.')
    if action=='models':
        import urllib.request
        endpoint='https://api.openai.com/v1/models'
        request=urllib.request.Request(endpoint,headers={'Authorization':'Bearer '+key})
        with urllib.request.urlopen(request,timeout=30) as response: data=json.load(response)
        return dict(models=sorted(m['id'] for m in data['data']))
    project=Path(req['path']).expanduser().resolve()
    if action=='load':
        with lock(project):
            ideas.recover_addition(project)
            return snapshot(project)
    if action=='save_settings':
        with lock(project):
            config=read(project/'config.json');new=req['config']
            if not new['subject'].strip() or not 1<=new['count']<=10000 or not 50<=new['min_words']<=new['max_words']<=10000: raise ValueError('Check subject, article count (1–10,000), and word range (50–10,000).')
            if len(new['domains'])>100 or any(not re.fullmatch(r'[A-Za-z0-9.-]+\.[A-Za-z]{2,}',d) for d in new['domains']): raise ValueError('Use bare domain names, separated by commas.')
            new['model']=cli.validate_model(new['model'])
            # Only known non-secret settings are persisted.
            config.update({k:new[k] for k in ['subject','count','min_words','max_words','guidance','domains','model']})
            config['provider']=provider;save(project/'config.json',config)
            return snapshot(project)
    if action=='save_article':
        with lock(project):
            ident=req['id']
            if not re.fullmatch(r'e[0-9]{4,}',ident):raise ValueError('Invalid entry ID')
            path=project/'entries'/(ident+'.json');article=read(path)
            paragraphs=[]
            for p in re.split(r'\n\s*\n',req['body'].strip()):
                match=re.search(r'\[([0-9,\s]+)\]\s*$',p)
                if not match: raise ValueError('Each paragraph must end with source IDs, for example [1, 2].')
                paragraphs.append(dict(text=p[:match.start()].strip(),source_ids=[int(n.strip()) for n in match[1].split(',')]))
            article.update(paragraphs=paragraphs,summary=req['summary'])
            entries.validate(article,article['sources'],read(project/'config.json'),enforce_length=False)
            article.update(generation_mode='standard',review=dict(passed=False,skipped=True,issues=[],suggestions=[],mode='standard'),edited=True)
            save(path,article);return snapshot(project)
    if action=='save_preface':
        with lock(project):
            config=read(project/'config.json');planned=cli.load_ideas(project);done=cli.accepted(project,config,planned)
            if not req['text'].strip():raise ValueError('Preface cannot be empty.')
            save(project/'preface.json',dict(paragraphs=re.split(r'\n\s*\n',req['text'].strip()),fingerprint=book.fingerprint(done)))
            return snapshot(project)
    if action=='edit_idea':
        with lock(project):
            planned=cli.load_ideas(project);ident=req['id']
            if (project/'entries'/(ident+'.json')).exists():raise ValueError('Completed article metadata cannot be changed here.')
            item=next(i for i in planned if i['id']==ident)
            if any(not req[k].strip() for k in ['title','category','scope']):raise ValueError('Title, category, and scope are required.')
            if any(i['id']!=ident and ideas.normalized(i['title'])==ideas.normalized(req['title']) for i in planned):raise ValueError('Duplicate title.')
            item.update({k:req[k].strip() for k in ['title','category','scope']});save(project/'ideas.json',planned)
            return snapshot(project)
    argv=req['args']
    allowed={'init','add','ideas','generate','build','preface','export'}
    if not argv or argv[0] not in allowed:raise ValueError('Unknown operation.')
    # The native host supplies all arguments; credentials are never in argv.
    args=cli.parser().parse_args([argv[0],str(project)]+argv[1:])
    cli.API=lambda model=None,log=None:API(model,log,provider=provider,key=key)
    with contextlib.redirect_stdout(Log(key)),contextlib.redirect_stderr(Log(key)): cli.run(args)
    return snapshot(project)

def main():
    req=json.loads(sys.stdin.readline());key=req.get('key','')
    try:emit('result',**execute(req))
    except Exception as error:
        message=str(error);emit('error',message=message.replace(key,'[redacted]') if key else message);return 1
    return 0
if __name__=='__main__':raise SystemExit(main())
