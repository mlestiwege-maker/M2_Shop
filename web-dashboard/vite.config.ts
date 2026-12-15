import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

// Served by the Express backend under /dashboard in production.
// In dev (`npm run dev`), /api and /uploads are proxied to the backend.
export default defineConfig({
  base: '/dashboard/',
  plugins: [react()],
  server: {
    port: 5173,
    proxy: {
      '/api': 'http://localhost:5000',
      '/uploads': 'http://localhost:5000',
    },
  },
});
