// Repeatable slow Chat stream for PhoneUITests/testSlowReplyCanSwitchOffline.
// Does not read app configuration or forward messages to a provider.
import { createServer } from 'node:http';

const server = createServer((req, res) => {
  req.resume();
  if (req.url !== '/api/v1/chat/stream' || req.method !== 'POST') {
    res.writeHead(404).end();
    return;
  }
  res.writeHead(200, { 'Content-Type': 'text/event-stream' });
  const send = (event) => res.write('data: ' + JSON.stringify(event) + '\n\n');
  const status = (code, message) => send({ type: 'status', code, message });
  status('received', 'Request received');
  status('catalog', 'Loaded 30 recipes');
  status('generating', 'Working on your request…');
  const timers = [
    setTimeout(() => status('composing', 'Putting the reply together…'), 2600),
    setTimeout(() => {
      send({ type: 'text-delta', id: 'answer', delta: 'I have an idea for your tomatoes.' });
      status('reply', 'Reply started');
    }, 6200),
    setTimeout(() => {
      send({ type: 'finish' });
      res.end();
    }, 45000),
  ];
  const ping = setInterval(() => res.write(': keep-alive\n\n'), 8000);
  res.once('close', () => {
    timers.forEach(clearTimeout);
    clearInterval(ping);
  });
});
server.listen(43183, '127.0.0.1', () => console.log('Slow stream ready on 127.0.0.1:43183'));
