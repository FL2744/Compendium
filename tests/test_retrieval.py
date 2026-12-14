import io
import json
import unittest
from unittest.mock import patch
from urllib.error import HTTPError
from compendium import retrieval

class Model:
 def __init__(self):self.synthesized=False
 def call(self,prompt,schema=None):
  if not self.synthesized and schema:return {'queries':['topic'],'urls':['https://invented.example/']},[]
  self.synthesized=True;self.prompt=prompt;return 'Evidence brief',[]

def page(url):return dict(url=url,title='Source',text='Actual source text')

class RetrievalTests(unittest.TestCase):
 def test_supported_backend_and_fallback(self):
  model=Model()
  def search(query,**kw):
   self.assertNotIn(kw['backend'],['bing','auto'])
   if kw['backend']=='yahoo':raise RuntimeError('unavailable')
   return [{'href':'https://a.edu/one'},{'href':'https://b.edu/two'}]
  with patch('ddgs.DDGS') as searcher,patch.object(retrieval,'fetch',side_effect=page),patch.object(retrieval,'reference_candidates',return_value=[]) as fallback:
   searcher.return_value.text.side_effect=search
   _,sources=retrieval.research(model,'topic')
  self.assertEqual(len(sources),2);fallback.assert_not_called()
  self.assertNotIn('invented.example',model.prompt)
 def test_reference_discovery_after_failed_search(self):
  model=Model()
  with patch('ddgs.DDGS') as searcher,patch.object(retrieval,'reference_candidates',return_value=['https://a.edu/one','https://b.edu/two']),patch.object(retrieval,'fetch',side_effect=page):
   searcher.return_value.text.side_effect=RuntimeError('unavailable')
   _,sources=retrieval.research(model,'topic')
  self.assertEqual(len(sources),2);self.assertIn('Actual source text',model.prompt)
 def test_domain_filters_apply_to_supplied_fallback_and_redirects(self):
  model=Model()
  with patch('ddgs.DDGS') as searcher,patch.object(retrieval,'reference_candidates',return_value=['https://outside.edu/one','https://allowed.edu/redirect']),patch.object(retrieval,'fetch',return_value=page('https://outside.edu/final')) as fetch:
   searcher.return_value.text.return_value=[]
   with self.assertRaisesRegex(ValueError,'excluded by domain filters'):retrieval.research(model,'https://outside.edu/given',domains=['allowed.edu'])
  fetch.assert_called_once_with('https://allowed.edu/redirect');self.assertFalse(model.synthesized)
 def test_failures_are_counted_and_prevent_synthesis(self):
  model=Model()
  with patch('ddgs.DDGS') as searcher,patch.object(retrieval,'reference_candidates',return_value=[]),patch.object(retrieval,'fetch',side_effect=HTTPError('https://a.edu',403,'Forbidden',{},None)):
   searcher.return_value.text.return_value=[{'href':'https://a.edu/page'}]
   with self.assertRaisesRegex(ValueError,'1 blocked/rate-limited pages'):retrieval.research(model,'topic')
  self.assertFalse(model.synthesized)
 def test_reference_discovery_fetches_only_returned_page_keys(self):
  data={'pages':[{'key':'Topic_Name'}]}
  with patch('urllib.request.urlopen',return_value=io.BytesIO(json.dumps(data).encode())),patch.object(retrieval,'fetch',return_value=dict(reference_urls=['http://old.edu/a','https://new.edu/b'])) as fetch:
   urls=retrieval.reference_candidates('topic')
  fetch.assert_called_once_with('https://en.wikipedia.org/wiki/Topic_Name');self.assertEqual(urls[0],'https://new.edu/b')
