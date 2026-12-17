"""Add explicit startup diagnostics to the exported Godot web shell."""
from pathlib import Path
p=Path("build/web/index.html")
s=p.read_text(encoding="utf-8")
html=r'''
<style>
#threeages-boot { position:fixed; inset:0; z-index:10000; display:flex; flex-direction:column; justify-content:center; align-items:center; background:#121b24; color:#eee; font:18px system-ui,sans-serif; text-align:center; padding:24px; pointer-events:none; }
#threeages-boot h1 { font-size:clamp(23px,4vw,42px); margin:0 0 16px; color:#e6c98e; }
#threeages-boot small { max-width:650px; color:#bccad3; margin-top:15px; overflow-wrap:anywhere; }
#threeages-progress { width:min(380px,75vw); margin-top:18px; accent-color:#d5b46d; }
</style>
<div id="threeages-boot"><h1>สามวัยพิชิตอสูร</h1><div id="threeages-message">กำลังโหลดเกมและแผนที่...</div><progress id="threeages-progress"></progress><small id="threeages-detail">กำลังโหลดไฟล์เกมเมืองหลัก</small></div>
<script>
window.threeAgesState = 'downloading';
(() => {
 const box=document.getElementById('threeages-boot'), msg=document.getElementById('threeages-message'), detail=document.getElementById('threeages-detail'), progress=document.getElementById('threeages-progress');
 window.threeAgesProgress=(current,total)=>{
   if(total>0){progress.max=total;progress.value=current;msg.textContent='กำลังโหลดเกม '+Math.round(current/total*100)+'%';detail.textContent=(current/1048576).toFixed(1)+' / '+(total/1048576).toFixed(1)+' MB';}
 };
 window.threeAgesError=(message)=>{box.style.display='flex';msg.textContent='เปิดเกมไม่สำเร็จ';detail.textContent=String(message).slice(0,500);progress.style.display='none';};
 window.addEventListener('threeages-state',()=>{
   if(['playable','menu'].includes(window.threeAgesState)){box.style.display='none';}
   else if(window.threeAgesState==='map_loading'){box.style.display='flex';msg.textContent='กำลังประกอบเมืองและหาจุดเกิดตัวละคร';detail.textContent='กำลังจัดฉากเมืองและตรวจพื้นเดิน';progress.removeAttribute('value');}
   else if(window.threeAgesState==='map_failed'){window.threeAgesError('โหลดก้อนแมพไม่สำเร็จ กรุณารีเฟรช');}
   else if(window.threeAgesState==='map_missing'){window.threeAgesError('ไม่พบข้อมูลแมพในเกมที่เผยแพร่');}
 });
 window.addEventListener('error', e=>window.threeAgesError(e.message||'Browser error'));
 window.addEventListener('unhandledrejection',e=>window.threeAgesError(e.reason));
 setTimeout(()=>{if(!['playable','menu'].includes(window.threeAgesState) && msg.textContent!=='เปิดเกมไม่สำเร็จ'){detail.textContent='เกมยังเริ่มไม่สำเร็จ หากข้อความนี้ค้าง กรุณารีเฟรชและแจ้งทีมพัฒนา';}},90000);
})();
</script>
'''
# Inject before Godot starts, after the body opens.
import re
s,n=re.subn(r"(<body[^>]*>)",lambda m:m.group(1)+html,s,count=1,flags=re.I)
if n!=1:
    raise SystemExit("Godot HTML shell body not found")
# Standard Godot shell defines this callback on the engine start options.
pattern=r"(onProgress\s*:\s*(?:function\s*)?\(current,\s*total\)\s*(?:=>\s*)?\{)"
s,n=re.subn(pattern,lambda m:m.group(1)+"\nwindow.threeAgesProgress(current,total);",s,count=1)
if n!=1:
    print("Progress callback not matched; indeterminate progress will still display")
# Expose errors from Godot's catch path, when present.
s=re.sub(r"(function\s+displayFailureNotice\s*\(err\)\s*\{)",lambda m:m.group(1)+"\nwindow.threeAgesError(err);",s,count=1)
p.write_text(s,encoding="utf-8")
print("Web startup overlay installed")
