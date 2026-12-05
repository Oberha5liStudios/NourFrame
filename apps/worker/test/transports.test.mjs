import assert from 'node:assert/strict';
import {generateKeyPairSync} from 'node:crypto';
import {test} from 'node:test';
import {activePlatforms,deliver} from '../dist/transports.js';

test('FCM uses a scoped access token, a device FID and a content-free update signal',async t=>{
  const saved=process.env.FCM_SERVICE_ACCOUNT_JSON;
  t.after(()=>{if(saved===undefined)delete process.env.FCM_SERVICE_ACCOUNT_JSON;else process.env.FCM_SERVICE_ACCOUNT_JSON=saved;});
  const {privateKey}=generateKeyPairSync('rsa',{modulusLength:2048});
  process.env.FCM_SERVICE_ACCOUNT_JSON=JSON.stringify({project_id:'test',client_email:'test@example.invalid',private_key:privateKey.export({format:'pem',type:'pkcs8'})});
  assert.ok(activePlatforms().includes('android'));
  let deliveries=0;
  t.mock.method(globalThis,'fetch',async(url,options)=>{
    if(url==='https://oauth2.googleapis.com/token'){
      const body=JSON.parse(Buffer.from(options.body.get('assertion').split('.')[1],'base64url'));
      assert.equal(body.scope,'https://www.googleapis.com/auth/firebase.messaging');
      return Response.json({access_token:'test-only',expires_in:3600});
    }
    assert.equal(url,'https://fcm.googleapis.com/v1/projects/test/messages:send');
    assert.equal(options.headers.Authorization,'Bearer test-only');
    const {message}=JSON.parse(options.body);
    assert.equal(message.fid,'synthetic-id');
    assert.deepEqual(message.data,{type:'plan_updated',week:'2032-03-08'});
    deliveries++;
    if(deliveries===2)return Response.json({error:{details:[{errorCode:'UNREGISTERED'}]}},{status:404});
    if(deliveries===3)return Response.json({error:{}},{status:503});
    return Response.json({name:'test'});
  });
  assert.equal(await deliver('android','synthetic-id','2032-03-08'),'sent');
  assert.equal(await deliver('android','synthetic-id','2032-03-08'),'expired');
  await assert.rejects(deliver('android','synthetic-id','2032-03-08'),/503/);
});
