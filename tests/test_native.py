import contextlib
import importlib.util
import io
import json
from pathlib import Path
import socket
import tempfile
import unittest
from unittest.mock import patch
from compendium.api import API, obj, STRING
from compendium import retrieval, book
from compendium.storage import save, read

spec=importlib.util.spec_from_file_location('bridge',Path(__file__).parents[1]/'native/engine/bridge.py')
bridge=importlib.util.module_from_spec(spec);spec.loader.exec_module(bridge)

class NativeTests(unittest.TestCase):
 def test_arc_request_and_output_validation(self):
  payload={'choices':[{'finish_reason':'stop','message':{'content':'{"answer":"ok"}'}}]}
  with patch('urllib.request.urlopen',return_value=io.BytesIO(json.dumps(payload).encode())) as send:
   self.assertEqual(API('model',provider='VT ARC',key='test-secret').call('task',obj(answer=STRING))[0],{'answer':'ok'})
  request=send.call_args.args[0];body=json.loads(request.data)
  self.assertEqual(request.full_url,'https://llm-api.arc.vt.edu/api/v1/chat/completions')
  self.assertEqual(body['max_tokens'],8000)
  self.assertEqual(body['response_format'],{'type':'json_object'})
  payload['choices'][0]['finish_reason']='length'
  with patch('urllib.request.urlopen',return_value=io.BytesIO(json.dumps(payload).encode())),self.assertRaisesRegex(ValueError,'finish'):
   API('model',provider='VT ARC',key='test').call('task')
 def test_openai_route_preserved(self):
  payload={'status':'completed','output':[{'content':[{'type':'output_text','text':'hello','annotations':[{'type':'url_citation','url':'https://example.org'}]}]}]}
  with patch('urllib.request.urlopen',return_value=io.BytesIO(json.dumps(payload).encode())) as send:
   text,citations=API('gpt-6-luna',provider='OpenAI',key='test').call('task',search=True,domains=['example.org'])
  self.assertEqual(text,'hello');self.assertEqual(len(citations),1)
  self.assertEqual(json.loads(send.call_args.args[0].data)['tools'][0]['filters']['allowed_domains'],['example.org'])
 def test_retrieval_blocks_local_addresses(self):
  with patch('socket.getaddrinfo',return_value=[(socket.AF_INET,socket.SOCK_STREAM,6,'',('127.0.0.1',80))]):
   with self.assertRaisesRegex(ValueError,'Private'):retrieval.public_url('http://localhost')
  for url in ['file:///etc/passwd','https://user:pass@example.org','http://example.org:8080']:
   with self.assertRaises(ValueError):retrieval.public_url(url)
 def test_arc_uses_fetched_pages_not_snippets(self):
  class Fake:
   def call(self,prompt,schema=None):
    if schema:return {'queries':['test research'],'urls':[]},[]
    self.prompt=prompt;return 'brief',[]
  fake=Fake()
  with patch('ddgs.DDGS') as search,patch.object(retrieval,'fetch',side_effect=lambda url:dict(url=url,title='Source',text='Fetched full text')):
   search.return_value.text.return_value=[{'href':'https://example.edu/one','body':'Search snippet'},{'href':'https://example.org/two','body':'Search snippet'}]
   brief,cites=retrieval.research(fake,'task')
  self.assertEqual(len(cites),2);self.assertIn('Fetched full text',fake.prompt);self.assertNotIn('Search snippet',fake.prompt)
 def test_bridge_preserves_citations_and_stales_preface(self):
  with tempfile.TemporaryDirectory() as temp:
   p=Path(temp);config=dict(subject='Test',count=1,min_words=500,max_words=800,model='model',guidance='',domains=[])
   idea=dict(id='e0001',title='Article',category='Concept',scope='Scope')
   article=dict(**idea,paragraphs=[dict(text='Original',source_ids=[1,2])],summary='Summary',sources=[dict(id=1,url='https://a.edu',title='A'),dict(id=2,url='https://b.org',title='B')],generation_mode='standard',review=dict(passed=False,skipped=True,issues=[]),generated_at='2026-12-13',model='model')
   save(p/'config.json',config);save(p/'ideas.json',[idea]);save(p/'entries/e0001.json',article);save(p/'preface.json',dict(paragraphs=['Preface'],fingerprint=book.fingerprint([article])))
   req=dict(action='save_article',path=temp,id='e0001',body='Edited paragraph [1, 2]',summary='Edited synopsis',key='never-save-me')
   result=bridge.execute(req);self.assertEqual(result['items'][0]['body'],'Edited paragraph [1, 2]')
   edited=read(p/'entries/e0001.json');self.assertNotEqual(read(p/'preface.json')['fingerprint'],book.fingerprint([edited]))
   req['body']='No citation';self.assertRaises(ValueError,bridge.execute,req)
   self.assertNotIn('never-save-me',''.join(f.read_text() for f in p.rglob('*.json')))
 def test_model_discovery_provider_endpoint(self):
  with patch('urllib.request.urlopen',return_value=io.BytesIO(b'{"data":[{"id":"z"},{"id":"a"}]}')) as send:
   self.assertEqual(bridge.execute(dict(action='models',provider='OpenAI',key='test'))['models'],['a','z'])
  self.assertEqual(send.call_args.args[0].full_url,'https://api.openai.com/v1/models')
 def test_native_bridge_rejects_arc(self):
  with self.assertRaisesRegex(ValueError,'OpenAI only'):
   bridge.execute(dict(action='models',provider='VT ARC',key='test'))
