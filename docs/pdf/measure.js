// injected measurement script
(function(){
  var out = [];
  var pages = document.querySelectorAll('.page');
  for (var i=0;i<pages.length;i++){
    var p = pages[i];
    var pr = p.getBoundingClientRect();
    var maxB = 0, worst = '';
    var nodes = p.querySelectorAll('*');
    for (var j=0;j<nodes.length;j++){
      var n = nodes[j];
      if (n.closest('.pfoot')) continue;
      var r = n.getBoundingClientRect();
      if (r.height === 0) continue;
      if (r.bottom > maxB){ maxB = r.bottom; worst = n.tagName + '.' + (n.className||'').toString().slice(0,30); }
    }
    var pageH = pr.height;
    var footerTop = pr.top + pageH - 9*3.7795 - 8*3.7795; // footer zone approx
    var overflow = (maxB - (pr.top + pageH)) / 3.7795; // mm past page bottom
    out.push('PAGE ' + (i+1) + ' h=' + pageH.toFixed(0) + ' contentBottom=' + ((maxB-pr.top)/3.7795).toFixed(1) + 'mm overflow=' + overflow.toFixed(1) + 'mm worst=' + worst);
  }
  var pre = document.createElement('pre');
  pre.id = 'MEASURE';
  pre.textContent = out.join('\n');
  document.body.appendChild(pre);
})();
