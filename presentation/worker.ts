interface AssetsBinding {
  fetch(request: Request): Promise<Response>;
}

interface WorkerEnv {
  ASSETS: AssetsBinding;
  BACKEND_HEALTH_URL?: string;
  VITE_API_URL?: string;
}

export default {
  async fetch(request: Request, env: WorkerEnv): Promise<Response> {
    return env.ASSETS.fetch(request);
  },

  async scheduled(_controller: unknown, env: WorkerEnv): Promise<void> {
    const rawBase = (env.BACKEND_HEALTH_URL || env.VITE_API_URL || '').trim();
    if (!rawBase) {
      console.log('keep-alive skipped: BACKEND_HEALTH_URL is not configured');
      return;
    }
    const base = rawBase.replace(/\/+$/, '');
    const target = base.endsWith('/health') ? base : `${base}/health`;
    try {
      const res = await fetch(target, {
        method: 'GET',
        headers: { 'User-Agent': 'VitalAI-Cloudflare-KeepAlive/1.0' },
      });
      console.log(`keep-alive ${target} -> HTTP ${res.status}`);
    } catch (err) {
      console.error(`keep-alive ${target} failed`, err);
    }
  },
};
