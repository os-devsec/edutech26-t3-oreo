import { resolve } from 'node:path';
import { defineConfig, loadEnv } from 'vite';

export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, resolve(process.cwd(), '../..'), '');
  return {
    envDir: resolve(process.cwd(), '../..'),
    esbuild: { jsx: 'automatic' },
    server: {
      proxy: {
        '/api': {
          target: 'http://127.0.0.1:8001',
          changeOrigin: true,
          configure(proxy) {
            proxy.on('proxyReq', (proxyReq) => {
              if (env.INTERNAL_API_TOKEN) proxyReq.setHeader('Authorization', `Bearer ${env.INTERNAL_API_TOKEN}`);
            });
          },
        },
      },
    },
  };
});
