import type { RequestHandler } from 'express';

function limit(name: string, fallback: number) {
  const n = Number(process.env[name]);
  return Number.isSafeInteger(n) && n > 0 ? n : fallback;
}

// A single API replica on the lightweight server. Both keys must pass.
export function generationLimits(): RequestHandler {
  const minute = limit('AI_MINUTE_LIMIT', 15),
    day = limit('AI_DAY_LIMIT', 200);
  const maximum = limit('AI_CONCURRENCY', 4);
  const buckets = new Map<string, number[]>();
  let active = 0,
    lastSweep = 0;
  return (req, res, next) => {
    if (
      req.method !== 'POST' ||
      !/^\/api\/(v1\/)?(chat\/|ingredients\/(?!seasonal-suggestions)|recipes\/|recommendations\/|cooking[-/]|video-config\/auth)/i.test(
        req.path,
      )
    )
      return next();
    const now = Date.now();
    if (now - lastSweep >= 60000) {
      for (const [key, times] of buckets) if (times.at(-1)! <= now - 86400000) buckets.delete(key);
      lastSweep = now;
    }
    const keys = ['ip:' + req.ip];
    const device = req.get('X-Murphy-Device');
    if (device && /^[a-f0-9-]{36}$/i.test(device)) keys.push('device:' + device.toLowerCase());
    const entries = keys.map((key) => (buckets.get(key) ?? []).filter((t) => t > now - 86400000));
    if (
      entries.some((ts) => ts.length >= day || ts.filter((t) => t > now - 60000).length >= minute) ||
      buckets.size >= 50000 ||
      active >= maximum
    ) {
      res.status(429).json({ error: { code: 'RATE_LIMITED', message: 'Please try again later.' } });
      return;
    }
    keys.forEach((key, i) => buckets.set(key, [...entries[i], now]));
    active++;
    const controller = new AbortController();
    res.locals.signal = controller.signal;
    res.once('close', () => {
      controller.abort();
      active--;
    });
    next();
  };
}
