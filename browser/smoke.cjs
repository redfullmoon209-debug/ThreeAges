const {chromium}=require('playwright');
(async()=>{
 const browser=await chromium.launch({headless:true,args:['--no-sandbox','--enable-webgl','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--disable-dev-shm-usage']});
 const page=await browser.newPage({viewport:{width:960,height:540}});
 let fatal=null;
 page.on('console',m=>{if(['warning','error'].includes(m.type())) console.log('BROWSER',m.type(),m.text().slice(0,500)); if(/SCRIPT ERROR|SHADER ERROR|Failed to load script|Missing scene in pack|Map pack download\/mount failed/.test(m.text())) fatal=m.text();});
 page.on('pageerror',e=>console.log('PAGE_ERROR',String(e)));
 page.on('requestfailed',r=>console.log('REQUEST_FAILED',r.url(),r.failure()?.errorText));
 try {
   await page.goto(process.env.THREEAGES_TEST_URL || 'http://127.0.0.1:8765/',{waitUntil:'domcontentloaded',timeout:60000});
   await page.waitForURL(url => /\/v[0-9a-f]{12}\/$/.test(url.pathname), {timeout:60000,waitUntil:'domcontentloaded'});
   await page.waitForFunction(()=>window.threeAgesState==='menu',{},{timeout:300000});
   await page.screenshot({path:'browser-smoke-menu.png'});
   await page.locator('canvas').first().focus();
   await page.keyboard.press('Enter',{delay:150});
   const deadline=Date.now()+300000;
   while(Date.now()<deadline){if(fatal) throw new Error(fatal); const state=await page.evaluate(()=>window.threeAgesState).catch(()=>null); if(state==='playable') break; if(['map_failed','map_missing'].includes(state)) throw new Error('Map startup failed'); await new Promise(r=>setTimeout(r,1000));}
   if(!(await page.evaluate(()=>window.threeAgesState==='playable'))) throw new Error('Playable state not reached');
   await page.waitForTimeout(3000);
   if(fatal) throw new Error(fatal);
   if(!(await page.evaluate(()=>window.threeAgesState==='playable' && getComputedStyle(document.getElementById('threeages-boot')).display==='none'))) throw new Error('Game overlay remains visible');
   if(process.env.THREEAGES_EXPECT_VERSION && !page.url().includes('/v'+process.env.THREEAGES_EXPECT_VERSION.slice(0,12)+'/')) throw new Error('Unexpected published version: '+page.url());
   const info=await page.evaluate(()=>({clean:window.threeAgesCleanCity,buildings:window.threeAgesBuildingCount,pos:window.threeAgesPosition}));
   if(!info.clean || info.buildings<8 || !info.pos || Math.hypot(info.pos[0],info.pos[2])<7) throw new Error('Clean city acceptance failed: '+JSON.stringify(info));
   await page.waitForFunction(()=>window.threeAgesAvatar==='male' && window.threeAgesMotionTracks>=12,{},{timeout:30000});
   const shot=await page.screenshot({path:'browser-smoke.png'});
   await page.keyboard.press('F2',{delay:120});
   await page.waitForFunction(()=>window.threeAgesAvatar==='female' && window.threeAgesMotionTracks>=12,{},{timeout:30000});
   await page.screenshot({path:'browser-smoke-female.png'});
   await page.keyboard.press('F2',{delay:120});
   await page.waitForFunction(()=>window.threeAgesAvatar==='male' && window.threeAgesMotionTracks>=12,{},{timeout:30000});
   console.log('CORPSEWAR_BOTH_AVATARS_OK');
   const pink=await page.evaluate(async (data)=>{
      const im=new Image(); im.src=data; await im.decode();
      const c=document.createElement('canvas');c.width=im.width;c.height=im.height;
      const ctx=c.getContext('2d');ctx.drawImage(im,0,0);
      const pixels=ctx.getImageData(0,0,c.width,c.height).data;
      let count=0;for(let i=0;i<pixels.length;i+=4){if(pixels[i]>=245 && pixels[i+1]<=12 && pixels[i+2]>=245)count++;}
      return count;
   },'data:image/png;base64,'+shot.toString('base64'));
   console.log('CITY_VISUAL_CHECK exact_magenta_pixels',pink,'buildings',info.buildings);
   if(pink>20) throw new Error('Visible magenta material in startup view: '+pink+' pixels');
   // Check the lower central world view, excluding the sky, HUD and touch controls.
   // This is a brightness regression guard, not a substitute for artistic review.
   const tone=await page.evaluate(async(data)=>{
     const im=new Image();im.src=data;await im.decode();
     const c=document.createElement('canvas');c.width=im.width;c.height=im.height;
     const ctx=c.getContext('2d');ctx.drawImage(im,0,0);
     const x=Math.floor(c.width*0.20),y=Math.floor(c.height*0.62);
     const w=Math.floor(c.width*0.60),h=Math.floor(c.height*0.29);
     const pix=ctx.getImageData(x,y,w,h).data;
     let n=0,over=0,sum=0,dark=0;
     for(let i=0;i<pix.length;i+=4){
       const r=pix[i],g=pix[i+1],b=pix[i+2];
       const l=0.2126*r+0.7152*g+0.0722*b;
       sum+=l;n++;
       if(r>225&&g>225)over++;
       if(l<35)dark++;
     }
     return {mean:sum/n,overbright:over/n,dark:dark/n};
   },'data:image/png;base64,'+shot.toString('base64'));
   console.log('VILLAGE_TONE_CHECK',JSON.stringify(tone));
   if(tone.overbright>0.18||tone.mean>200||tone.mean<55||tone.dark>0.55) throw new Error('Village exposure outside visual guard: '+JSON.stringify(tone));
   await page.locator('canvas').first().focus();
   // Verify actual player movement, not merely that the engine started.
   await page.keyboard.down('KeyD');
   await page.waitForTimeout(1400);
   await page.keyboard.up('KeyD');
   await page.waitForTimeout(700);
   const moved=await page.evaluate(()=>window.threeAgesPosition);
   if(!moved || Math.hypot(moved[0]-info.pos[0],moved[2]-info.pos[2])<0.25) throw new Error('Player movement failed');
   await page.screenshot({path:'browser-smoke-side.png'});
   if(fatal) throw new Error(fatal);
   // Reset, walk into the rim, jump in, settle, then jump out.
   const pos=()=>page.evaluate(()=>window.threeAgesPosition);
   await page.keyboard.press('KeyR',{delay:120});
   await page.waitForFunction(()=>Math.abs(window.threeAgesPosition[0])<0.15 && window.threeAgesPosition[2]>13.5,{},{timeout:15000});
   await page.keyboard.down('KeyW');
   try {
     await page.waitForFunction(()=>window.threeAgesPosition[2]<4.95,{},{timeout:30000});
     await page.waitForTimeout(1200);
     const rim=await pos();
     if(rim[2]<4.45 || rim[2]>4.95) throw new Error('Fountain rim collision failed: '+JSON.stringify(rim));
     await page.keyboard.down('ShiftLeft');
     await page.keyboard.press('Space',{delay:120});
     await page.waitForFunction(()=>window.threeAgesPosition[2]<3.25,{},{timeout:15000});
   } finally {
     await page.keyboard.up('KeyW');
     await page.keyboard.up('ShiftLeft');
   }
   await page.waitForFunction(()=>{const p=window.threeAgesPosition;return window.threeAgesGrounded && p[1]>0.35 && p[1]<0.58 && Math.hypot(p[0],p[2])>0.9 && Math.hypot(p[0],p[2])<3.45;},{},{timeout:20000});
   const inside=await pos();
   await page.waitForTimeout(1500);
   const standing=await pos();
   if(Math.hypot(standing[0]-inside[0],standing[2]-inside[2])>0.25) throw new Error('Fountain standing failed');
   await page.screenshot({path:'browser-smoke-fountain.png'});
   await page.keyboard.down('KeyS');
   await page.keyboard.down('ShiftLeft');
   try {
     await page.keyboard.press('Space',{delay:120});
     await page.waitForFunction(()=>window.threeAgesPosition[2]>4.9,{},{timeout:15000});
   } finally {
     await page.keyboard.up('KeyS');
     await page.keyboard.up('ShiftLeft');
   }
   await page.waitForFunction(()=>window.threeAgesGrounded && window.threeAgesPosition[1]<0.18 && window.threeAgesPosition[2]>4.9,{},{timeout:15000});
   console.log('FOUNTAIN_PLAYTEST_OK rim blocked, jumped in, stood, jumped out',JSON.stringify(standing));
   if(fatal) throw new Error(fatal);
   console.log('BROWSER_PLAYABLE',page.url(),'CLEAN_CITY_BUILDINGS',info.buildings);
 } catch(e){
   console.log('STARTUP_STATE',await page.evaluate(()=>({state:window.threeAgesState,message:document.querySelector('#threeages-message')?.textContent,detail:document.querySelector('#threeages-detail')?.textContent})).catch(()=>null));
   await page.screenshot({path:'browser-smoke.png'}).catch(()=>{});
   throw e;
 } finally { await browser.close(); }
})().catch(e=>{console.error(e);process.exit(1)});
