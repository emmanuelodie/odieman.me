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
      side.id='sections';
      var title=doc.createElement('h2'), shut=doc.createElement('button');
      title.textContent='On this page';shut.type='button';shut.className='shut';shut.setAttribute('aria-label','Close the list');shut.textContent='\u00d7';
      side.appendChild(title);side.appendChild(shut);side.appendChild(ul);body.insertBefore(side,body.firstChild);

      /* small screens: one button opens the same list from the bottom edge */
      var open=doc.createElement('button'), scrim=null;
      open.type='button';open.className='side-btn';open.setAttribute('aria-expanded','false');open.setAttribute('aria-controls','sections');
      open.innerHTML='<svg viewBox="0 0 18 18" aria-hidden="true"><path d="M1 3h16M1 9h16M1 15h10" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"/></svg>Sections';
      doc.body.appendChild(open);
      var setList=function(on,back){
        side.classList.toggle('open',on);open.setAttribute('aria-expanded',on?'true':'false');
        if(on&&!scrim){scrim=doc.createElement('div');scrim.className='scrim';scrim.addEventListener('click',function(){setList(false,true);});doc.body.appendChild(scrim);shut.focus();}
        if(!on&&scrim){scrim.remove();scrim=null;if(back)open.focus();}
      };
      open.addEventListener('click',function(){setList(true);});
      shut.addEventListener('click',function(){setList(false,true);});
      ul.addEventListener('click',function(e){if(e.target.closest('a'))setList(false);});
      doc.addEventListener('keydown',function(e){if(e.key==='Escape'&&scrim)setList(false,true);});
      var foot=doc.querySelector('footer.foot');
      var busy=false, mark=function(){
        busy=false;var n=0;
        heads.forEach(function(h,i){if(h.getBoundingClientRect().top<160)n=i;});
        links.forEach(function(a,i){a.classList.toggle('on',i===n);});
        open.classList.toggle('on',body.getBoundingClientRect().top<200&&!(foot&&foot.getBoundingClientRect().top<innerHeight));
        var on=links[n], u=ul.getBoundingClientRect(), r=on.getBoundingClientRect();
        if(!scrim&&(r.bottom>u.bottom||r.top<u.top))ul.scrollTop+=r.top-u.top-u.height/2;
      };
      addEventListener('scroll',function(){if(!busy){busy=true;requestAnimationFrame(mark);}},{passive:true});
      mark();
    }
  }

  /* tables whose cells are sentences: every cell learns its heading, so a phone can show each row as a card */
  each(doc.querySelectorAll('.tscroll:not(.fit)>table.bench'),function(t){
    var rows=t.rows, head=rows[0];
    if(!head||head.querySelector('td')||head.cells.length<2||rows.length>40||t.querySelector('td.c,td[rowspan]'))return;
    var names=[];if(head.cells.length>2)each(head.cells,function(c){names.push(c.textContent.trim());});
    t.setAttribute('role','table');head.setAttribute('role','row');each(head.cells,function(c){c.setAttribute('role','columnheader');});
    each(rows,function(r,i){
      if(!i)return;
      r.setAttribute('role','row');
      each(r.cells,function(c,k){
        c.setAttribute('role','cell');
        var x=c.textContent.trim();
        if(!x||x==='\u2013')c.classList.add('none');
        else if(k&&c.colSpan<2&&names[k])c.setAttribute('data-th',names[k]);
      });
    });
    t.parentNode.classList.add('cards');
  });

  /* whatever still slides sideways can be reached and moved with the keyboard */
  var said={}, reach=function(){
    each(doc.querySelectorAll('.tscroll,.tw,.ref-wrap,.formula'),function(w){
      if(w.scrollWidth>w.clientWidth+1||w.scrollHeight>w.clientHeight+1&&getComputedStyle(w).overflowY!=='visible'){
        if(w.hasAttribute('tabindex'))return;
        w.tabIndex=0;w.setAttribute('role','region');
        var s=w.closest('section'), h='';
        if(s)each(s.querySelectorAll('h2,h3,figcaption'),function(x){if(x.compareDocumentPosition(w)&4)h=x.textContent.trim();});
        h=h||'Table';said[h]=(said[h]||0)+1;
        w.setAttribute('aria-label',h+(said[h]>1?' ('+said[h]+')':'')+', scrolls');
      }else if(w.getAttribute('role')==='region'){w.removeAttribute('tabindex');w.removeAttribute('role');w.removeAttribute('aria-label');}
    });
  };
  reach();addEventListener('load',reach);addEventListener('resize',reach);doc.addEventListener('toggle',reach,true);

  /* one film at a time */
  doc.addEventListener('play',function(e){each(doc.querySelectorAll('video'),function(v){if(v!==e.target&&!v.paused)v.pause();});},true);

  /* the pictures of folded films load when the fold is opened */
  each(doc.querySelectorAll('details.more-videos'),function(d){
    d.addEventListener('toggle',function(){each(d.querySelectorAll('video[data-poster]'),function(v){v.poster=v.getAttribute('data-poster');v.removeAttribute('data-poster');});});
  });
})();
