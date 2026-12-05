import { AccessTokenVerifier, loadEnvironment } from '@healthos/configuration';
import {
  AccountService,createDatabase,
  ActivityService,
  HevyService,
  ProgressService,
  PlanningService,
  NutritionService,
  PostgresHealthRepository,
} from '@healthos/database';
import { HealthService } from '@healthos/domain';
import {ProgressFiles} from './progress-files.js';
import {eraseIdentity} from './account.js';
import { buildApi } from './app.js';

const environment = loadEnvironment();
const { db, close } = createDatabase(environment.DATABASE_URL);
const hevy = new HevyService(db, {
  encryptionKey: environment.HEVY_ENCRYPTION_KEY,
  clientId: environment.HEVY_CLIENT_ID,
  clientSecret: environment.HEVY_CLIENT_SECRET,
  redirectUri: environment.HEVY_REDIRECT_URI,
});
const accounts=new AccountService(db);
const files=ProgressFiles.configured(environment);
const app = buildApi(
  environment,
  new HealthService(new PostgresHealthRepository(db)),
  new AccessTokenVerifier(environment,(subject)=>accounts.status(subject)),
  new NutritionService(db),
  undefined,
  new PlanningService(db),
  new ProgressService(db),
  new ActivityService(db),
  hevy,accounts,
);

await app.listen({ host: environment.API_HOST, port: environment.API_PORT });

let cleanup:Promise<void>|undefined;
function maintain(){cleanup??=accounts.maintain(environment.AUDIT_RETENTION_DAYS,async(subject,hasFiles)=>{if(hasFiles&&!files)throw Error('Storage unavailable');await files?.eraseAccount(subject);await eraseIdentity(environment,subject);}).catch(()=>app.log.warn('Account maintenance will retry')).finally(()=>{cleanup=undefined;});}
let active: Promise<void> | undefined;
const tick = () => {
  maintain();
  if (!active)
    active = hevy
      .synchronizeDue()
      .catch(() => app.log.warn('Hevy scheduler temporarily unavailable'))
      .finally(() => {
        active = undefined;
      });
};
const timer = setInterval(tick, 60000);
timer.unref();
tick();
async function shutdown() {
  clearInterval(timer);
  await Promise.all([active,cleanup]);
  await app.close();
  await close();
}
process.once('SIGINT', () => void shutdown());
process.once('SIGTERM', () => void shutdown());
