import { loadEnvironment } from '@healthos/configuration';
import { ProgressFiles } from './progress-files.js';
const storage = ProgressFiles.configured(loadEnvironment());
if (!storage) throw new Error('Configure the S3 endpoint, bucket, region and credentials first.');
await storage.initialize();
console.log('Private progress bucket ready.');
