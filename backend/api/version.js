// Public, no secrets: which server version runs here (the app and the updater compare it
// with the latest release in the Tods repository).
import { SERVER_VERSION, MIN_APP_BUILD } from '../lib/version.js';

export default function handler(req, res) {
  res.setHeader('Cache-Control', 'no-store');
  res.status(200).json({ name: 'tods-server', version: SERVER_VERSION, minAppBuild: MIN_APP_BUILD });
}
