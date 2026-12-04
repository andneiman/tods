// Demo server only (DEMO_SEED=1): fills an empty server with sample tasks, so App Review
// and anyone trying the demo connection see a realistic list right away.
import { setRecord } from './store.js';

export function seedDemoIfEmpty(state) {
  if (process.env.DEMO_SEED !== '1') return;
  if (Object.values(state.records).some((r) => r.kind === 'task')) return;
  const now = Date.now();
  let n = 0;
  const id = (p) => `demo-${p}-${++n}`;
  const add = (kind, data) => {
    const rid = id(kind);
    setRecord(state, rid, kind, { createdAt: now - n * 60000, ...data }, false, now);
    return rid;
  };
  const work = add('list', { name: 'Work', position: 1 });
  const home = add('list', { name: 'Home', position: 2 });

  const launch = add('task', { title: 'Prepare the product launch', listId: work, myDay: true, important: true, position: 1, myDayPosition: 1 });
  add('step', { title: 'write release notes', taskId: launch, position: 1 });
  add('step', { title: 'record a short demo video', taskId: launch, position: 2, important: true });
  add('step', { title: 'book the meeting room', taskId: launch, position: 3, completed: true, completedAt: now });
  add('task', { title: 'Reply to the design feedback', listId: work, myDay: true, position: 2, myDayPosition: 2 });
  add('task', { title: 'To Do', listId: work, isSection: true, position: 3 });
  add('task', { title: 'Review the quarterly budget', listId: work, position: 4 });
  add('task', { title: 'Plan next sprint', listId: work, important: true, position: 5 });

  add('task', { title: 'Buy groceries', listId: home, myDay: true, position: 1, myDayPosition: 3 });
  add('task', { title: 'Call the plumber', listId: home, position: 2 });
  add('task', { title: 'Water the plants', listId: home, position: 3, completed: true, completedAt: now });

  const start = add('list', { name: 'Get started', position: 0 });
  const server = add('task', { title: 'Use your own server', listId: start, myDay: true, important: true, position: 1, myDayPosition: 0 });
  add('step', { title: 'deploy the Tods server to your Vercel account', taskId: server, position: 1, completed: true, completedAt: now });
  add('step', { title: 'copy the connection code (tods://setup…)', taskId: server, position: 2 });
  add('step', { title: 'paste it in Settings → Connection Code', taskId: server, position: 3 });
  const ai = add('task', { title: 'Connect an AI assistant', listId: start, myDay: true, position: 2, myDayPosition: 0.5 });
  add('step', { title: 'in Claude or ChatGPT, add a custom connector', taskId: ai, position: 1 });
  add('step', { title: "paste your server's connector URL", taskId: ai, position: 2 });
  add('step', { title: 'ask: "What\'s on my day?"', taskId: ai, position: 3 });
  const mac = add('task', { title: 'Sync with your Mac', listId: start, position: 3 });
  add('step', { title: 'install Tods on your Mac', taskId: mac, position: 1 });
  add('step', { title: 'open the same connection code there', taskId: mac, position: 2 });
  add('step', { title: 'complete this task on one device and watch it update on the other', taskId: mac, position: 3 });
}
