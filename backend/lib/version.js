// The server's own version. Bump it before "release server": the release workflow
// publishes it as the GitHub release server-v<version>, and every Tods server checks
// those releases to update itself.
export const SERVER_VERSION = '1.0.0';

// The oldest app build that works with this server. Apps older than this are asked to update.
export const MIN_APP_BUILD = 1;
