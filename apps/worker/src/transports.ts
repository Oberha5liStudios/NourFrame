import { connect } from 'node:http2';
import { importPKCS8, SignJWT } from 'jose';

const env = process.env;
export const activePlatforms = () => [
  ...(env.FCM_SERVICE_ACCOUNT_JSON ? ['android'] : []),
  ...(env.APNS_PRIVATE_KEY && env.APNS_KEY_ID && env.APNS_TEAM_ID && env.APNS_TOPIC ? ['ios'] : []),
];
let googleToken: { token: string; expires: number } | undefined;
async function fcm(token: string, week: string) {
  const credentials = JSON.parse(env.FCM_SERVICE_ACCOUNT_JSON!);
  if (!googleToken || googleToken.expires < Date.now() + 60000) {
    const assertion = await new SignJWT({ scope: 'https://www.googleapis.com/auth/firebase.messaging' })
      .setProtectedHeader({ alg: 'RS256' })
      .setIssuer(credentials.client_email)
      .setAudience('https://oauth2.googleapis.com/token')
      .setIssuedAt()
      .setExpirationTime('1h')
      .sign(await importPKCS8(credentials.private_key, 'RS256'));
    const res = await fetch('https://oauth2.googleapis.com/token', {
      method: 'POST',
      body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion }),
      signal: AbortSignal.timeout(15000),
    });
    if (!res.ok) throw new Error('FCM authentication failed (' + res.status + ')');
    const body = (await res.json()) as { access_token: string; expires_in: number };
    googleToken = { token: body.access_token, expires: Date.now() + body.expires_in * 1000 };
  }
  const res = await fetch(
    'https://fcm.googleapis.com/v1/projects/' + encodeURIComponent(credentials.project_id) + '/messages:send',
    {
      method: 'POST',
      headers: { Authorization: 'Bearer ' + googleToken.token, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        message: {
          fid: token,
          data: { type: 'plan_updated', week },
          android: { collapse_key: 'plan-updates', ttl: '86400s' },
        },
      }),
      signal: AbortSignal.timeout(15000),
    },
  );
  if (res.ok) return 'sent';
  const body = (await res.json()) as { error?: { details?: { errorCode?: string }[] } };
  if (body.error?.details?.some((d) => d.errorCode === 'UNREGISTERED')) return 'expired';
  if (res.status === 401) googleToken = undefined;
  throw new Error('FCM delivery failed (' + res.status + ')');
}
let appleToken: { token: string; created: number } | undefined;
async function apns(token: string, week: string) {
  if (!appleToken || appleToken.created < Date.now() - 45 * 60000) {
    const key = await importPKCS8(env.APNS_PRIVATE_KEY!.replaceAll('\\n', '\n'), 'ES256');
    appleToken = {
      created: Date.now(),
      token: await new SignJWT({})
        .setProtectedHeader({ alg: 'ES256', kid: env.APNS_KEY_ID! })
        .setIssuer(env.APNS_TEAM_ID!)
        .setIssuedAt()
        .sign(key),
    };
  }
  const client = connect(
    env.APNS_SANDBOX === 'true' ? 'https://api.sandbox.push.apple.com' : 'https://api.push.apple.com',
  );
  try {
    return await new Promise<'sent' | 'expired'>((resolve, reject) => {
      client.once('error', reject);
      const req = client.request({
        ':method': 'POST',
        ':path': '/3/device/' + encodeURIComponent(token),
        authorization: 'bearer ' + appleToken!.token,
        'apns-topic': env.APNS_TOPIC!,
        'apns-priority': '5',
        'apns-push-type': 'background',
        'apns-collapse-id': 'plan-updates',
        'apns-expiration': String(Math.floor(Date.now() / 1000) + 86400),
      });
      let status = 0,
        body = '';
      req.setEncoding('utf8');
      req.setTimeout(15000, () => req.destroy(new Error('APNs delivery timeout')));
      req.on('response', (h) => (status = Number(h[':status'])));
      req.on('data', (c) => (body += c));
      req.once('error', reject);
      req.once('end', () => {
        if (status === 200) resolve('sent');
        else if (status === 410 || body.includes('"BadDeviceToken"')) resolve('expired');
        else reject(new Error('APNs delivery failed (' + status + ')'));
      });
      req.end(JSON.stringify({ aps: { 'content-available': 1 }, type: 'plan_updated', week }));
    });
  } finally {
    client.destroy();
  }
}
export const deliver = (platform: string, token: string, week: string) =>
  platform === 'ios' ? apns(token, week) : fcm(token, week);
