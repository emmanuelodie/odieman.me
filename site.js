/* odieman.me: small helpers for every page. Every page reads and works without them. */
(function(){
  var doc=document, root=doc.documentElement;
  root.classList.add('js');
  var each=function(list,fn){Array.prototype.forEach.call(list,fn);};

  /* the menu on small screens */
  var btn=doc.querySelector('.menu-btn'), nav=doc.getElementById('site-nav');
  if(btn&&nav){
    var setMenu=function(on){nav.classList.toggle('open',on);btn.setAttribute('aria-expanded',on?'true':'false');};
    btn.addEventListener('click',function(){setMenu(!nav.classList.contains('open'));});
    nav.addEventListener('click',function(e){if(e.target.closest('a'))setMenu(false);});
    doc.addEventListener('keydown',function(e){if(e.key==='Escape'&&nav.classList.contains('open')){setMenu(false);btn.focus();}});
  }

  /* home page: one question for each tool, and the lines of light that answer it */
  var ask=doc.getElementById('ask');
  if(ask){
    var KEYS={
      ams:'Each bright line on the water is one of the 268 dispensing lines behind this answer.',
      pps:'247 lines for 247 inpatients. The 110 bright ones were on an antibiotic.',
      vigi:'48 lines for the 48 patients given ceftriaxone that month. The 4 bright ones were given a rescue medicine the same day.'
    };
    var tabs=ask.querySelectorAll('[role="tab"]'), key=doc.getElementById('ask-key');
    var pick=function(tab,focus){
      var k=tab.id.replace('tab-','');
      each(tabs,function(t){
        var on=t===tab;
        t.setAttribute('aria-selected',on?'true':'false');
        t.tabIndex=on?0:-1;
        doc.getElementById(t.getAttribute('aria-controls')).hidden=!on;
      });
      each(doc.querySelectorAll('.path .set'),function(s){s.classList.toggle('on',s.getAttribute('data-set')===k);});
      if(key)key.textContent=KEYS[k];
      if(focus)tab.focus();
    };
    each(tabs,function(t,i){
      t.addEventListener('click',function(){pick(t);});
      t.addEventListener('keydown',function(e){
        var d=e.key==='ArrowRight'?1:e.key==='ArrowLeft'?-1:0;
        if(d){e.preventDefault();pick(tabs[(i+d+tabs.length)%tabs.length],true);}
      });
    });
  }

  /* home page: point at a tool and only its own exports stay lit */
  var suite=doc.querySelector('.suite');
  if(suite){
    each(suite.querySelectorAll('.dst'),function(d){
      var on=function(){suite.setAttribute('data-on',d.getAttribute('data-t'));}, off=function(){suite.removeAttribute('data-on');};
      d.addEventListener('pointerenter',on);d.addEventListener('pointerleave',off);
    });
  }

  /* long pages: a list of the sections beside the text, built from the page's own headings */
  var body=doc.querySelector('.doc[data-side]');
  if(body){
    var heads=[];
    each(body.children,function(s){
      if(s.tagName!=='SECTION')return;
      each(s.querySelectorAll('h2'),function(h){
        if(h.closest('details'))return;
        if(!h.id)h.id=(s.id&&s.querySelector('h2')===h)?s.id+'-title':'s-'+h.textContent.toLowerCase().replace(/[^a-z0-9]+/g,'-').replace(/^-|-$/g,'').slice(0,48);
        heads.push(h);
      });
    });
    if(heads.length>3){
      var side=doc.createElement('nav'), ul=doc.createElement('ul'), links=[];
      side.className='side';side.setAttribute('aria-label','On this page');
      heads.forEach(function(h){
        var li=doc.createElement('li'), a=doc.createElement('a');
        a.href='#'+h.id;a.textContent=h.textContent;li.appendChild(a);ul.appendChild(li);links.push(a);
      });
      side.appendChild(ul);body.insertBefore(side,body.firstChild);body.classList.add('with-side');
      var busy=false, mark=function(){
        busy=false;var n=0;
        heads.forEach(function(h,i){if(h.getBoundingClientRect().top<160)n=i;});
        links.forEach(function(a,i){a.classList.toggle('on',i===n);});
        var on=links[n], u=ul.getBoundingClientRect(), r=on.getBoundingClientRect();
        if(r.bottom>u.bottom||r.top<u.top)ul.scrollTop+=r.top-u.top-u.height/2;
      };
      addEventListener('scroll',function(){if(!busy){busy=true;requestAnimationFrame(mark);}},{passive:true});
      mark();
    }
  }
})();
