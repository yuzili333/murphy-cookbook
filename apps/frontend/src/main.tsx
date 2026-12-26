import React from 'react';
import ReactDOM from 'react-dom/client';

const admin = location.pathname.replace(/\/$/, '').endsWith('/cookbook-video-config');
const root = ReactDOM.createRoot(document.getElementById('root')!);
if (admin) {
  Promise.all([import('./components/VideoConfigPage'), import('./styles/global.css')]).then(
    ([{ VideoConfigPage }]) => root.render(<VideoConfigPage />),
  );
} else {
  if (import.meta.env.PROD && 'serviceWorker' in navigator) {
    navigator.serviceWorker.register(import.meta.env.BASE_URL + 'sw.js').catch(() => {
      console.warn('Offline cache unavailable');
    });
  }
  import('./kitchen/kitchen.css')
    .then(() => import('./App'))
    .then(({ default: App }) =>
      root.render(
        <React.StrictMode>
          <App />
        </React.StrictMode>,
      ),
    );
}
