// @ts-check
import { defineConfig } from 'astro/config';

export default defineConfig({
  output: 'static',
  site: 'https://martinwltzko.com',
  vite: {
    server: {
      watch: {
        ignored: ['**/.astro/chrome-*', '**/.astro/chrome-*/**']
      }
    }
  }
});
