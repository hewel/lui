export function schedule_microtask(task) {
  queueMicrotask(task);
}

export function set_timeout(delayMs, callback) {
  return setTimeout(callback, delayMs);
}

export function clear_timeout(timerId) {
  clearTimeout(timerId);
}
