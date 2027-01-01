// The canonical name is shared by each published Windows release.
// The landing page never downloads release data or submits a room code to GitHub.
const latest='https://github.com/yuangug/Naiwa-XIT/releases/latest';
const win=latest+'/download/Naiwa-XIT.exe';
const paths={pc:'M3 4h18v12H3z M9 20h6 M12 16v4',down:'M12 3v12 M7 10l5 5 5-5 M4 16v4h16v-4',out:'M6 18 18 6 M7 6h11v11',close:'M6 6l12 12 M18 6 6 18',copy:'M9 9h11v12H9z M4 15H3V3h11v2',ok:'M4 12l5 5L20 6',link:'M10 14l4-4 M9 7l2-2a5 5 0 0 1 7 7l-2 2 M15 17l-2 2a5 5 0 1 1-7-7l2-2'};
const ico=k=>'<svg aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="'+paths[k]+'"/></svg>';
const external=(id,url,word,cl='')=>'<a id="'+id+'" class="'+cl+'" target="_blank" rel="noreferrer noopener" referrerpolicy="no-referrer" href="'+url+'">'+word+'</a>';
const $=k=>document.getElementById(k);
export function downloadPanel(touch,invite){
 const landing=$('landing');
 const inline=!touch&&!invite;
 landing.classList.toggle('pc-primary',inline);
 landing.classList.toggle('invited',!!invite);
 const header=document.createElement('div');header.className='top-actions';
 $('fullscreen').before(header);
 header.innerHTML='<button type="button" id="pc-info" aria-label="下载 Windows 版" aria-haspopup="dialog" aria-controls="pc-download">'+ico('pc')+'<span>'+ (touch?'电脑版':invite?'下载电脑版':'版本与下载')+'</span></button>';
 header.append($('fullscreen'));
 landing.querySelector('header').append(header);
 if(!invite){
  $('pitch').textContent=touch?'破坏沙盒里击碎白莲，和朋友挑战魔丸。':'推荐 Windows 版　·　沙盒击碎莲池，挑战双阶段首领。';
 }
 if(inline){
  $('pitch').insertAdjacentHTML('afterend','<div class="exe-row">'+external('download-win',win,ico('down')+'<span><b>下载 Windows 版</b><small>GitHub 最新版　·　64 位 EXE　·　约 2.13 GB</small></span>'+ico('out'),'win-gold')+'</div><div class="quick-play">网页直接玩<i></i></div>');
  $('note').textContent='网页版首次约 790 MB，后续可复用缓存。';
 }
 const panel=document.createElement('dialog');
 panel.id='pc-download';panel.setAttribute('aria-labelledby','win-h');
 panel.innerHTML='<div class="win-heading"><div class="win-badge">'+ico('pc')+'</div><div><h2 id="win-h">Windows 电脑版</h2><small>64 位系统　·　单文件 EXE　·　约 2.13 GB</small></div><button id="pc-close" type="button" class="icon" aria-label="关闭下载说明" autofocus>'+ico('close')+'</button></div>'+
 '<p>推荐用电脑体验完整光影。下载后双击运行，可离线单人游玩，按 F2 与手机和网页玩家联机。</p>'+
 (invite?'<p id="win-invite">在电脑联机大厅输入房间码 <b></b></p>':'')+
 '<div class="win-actions">'+ (touch?'<button id="copy-release" class="win-gold" type="button">'+ico('copy')+'复制电脑版下载链接</button>':external('get-pc',win,ico('down')+'下载最新 EXE'+ico('out'),'win-gold'))+
 external('releases',latest,'GitHub 发布页与更新说明'+ico('out'),'win-more')+'</div>'+
 '<div id="win-extra">'+(touch?'把链接发到电脑，打开后下载 Naiwa-XIT.exe。': '如浏览器未开始下载，可从发布页选择 Naiwa-XIT.exe。')+'</div>'+
 '<div id="copy-fallback" hidden><label for="release-url">长按链接即可复制</label><input type="text" id="release-url" readonly></div>';
 $('game').append(panel);
 if(invite)panel.querySelector('#win-invite b').textContent=invite;
 $('pc-info').onclick=()=>panel.showModal();
 $('pc-close').onclick=()=>panel.close();
 panel.addEventListener('click',e=>{
  if(e.target!==panel)return;
  const r=panel.getBoundingClientRect();
  if(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom)panel.close();
 });
 if(touch){
  const copy=$('copy-release');$('win-extra').setAttribute('role','status');
  copy.onclick=async()=>{
   try{
    await navigator.clipboard.writeText(latest);
    copy.innerHTML=ico('ok')+'下载链接已复制';
    $('win-extra').textContent='已复制。把链接发到电脑，打开发布页后选择 Naiwa-XIT.exe。';
    $('copy-fallback').hidden=true;
   }catch{
    $('copy-fallback').hidden=false;
    $('release-url').value=latest;
    $('release-url').focus();$('release-url').select()
   }
  };
 }
 const extra=$('failure');
 extra.insertAdjacentHTML('beforeend',external('failed-exe',latest,ico('pc')+'前往 GitHub 下载电脑版'+ico('out'),'after-failure'));
}
