// Lets visitors try the drag gesture on the page, with the app's own rules:
// both buttons down, 50 points of mostly sideways movement, one switch per gesture.
const demo = document.getElementById("demo");
const mouse = demo.querySelector(".mouse");
const [left, right] = demo.querySelectorAll(".btn");
const steps = demo.querySelector(".steps");
let active = false, spent = false, dx = 0, dy = 0;

document.getElementById("hint").textContent =
  "Try it here with a mouse: hold left and right, then move left or right.";
steps.hidden = false;

function step(by) {
  const next = (Number(demo.dataset.ws) - 1 + by + 4) % 4 + 1;
  demo.classList.add("live");
  demo.dataset.ws = next;
  document.getElementById("say").textContent = `Workspace ${next}`;
}

function draw(buttons) {
  left.classList.toggle("on", Boolean(buttons & 1));
  right.classList.toggle("on", Boolean(buttons & 2));
  mouse.style.transform = active ? `translateX(${Math.max(-120, Math.min(120, dx))}px)` : "";
}

steps.addEventListener("click", (event) => {
  const by = Number(event.target.dataset.step);
  if (by) step(by);
});
demo.addEventListener("contextmenu", (event) => event.preventDefault());
demo.addEventListener("mousedown", (event) => {
  if (event.target.closest("button") || event.button === 1) return;
  demo.classList.add("live");
  if ((event.buttons & 3) === 3) {
    active = true;
    spent = false;
    dx = dy = 0;
  }
  draw(event.buttons);
});
addEventListener("mousemove", (event) => {
  if (!active) return;
  dx += event.movementX;
  dy += event.movementY;
  if (!spent && Math.abs(dx) >= 50 && Math.abs(dx) >= 2 * Math.abs(dy)) {
    spent = true;
    step(dx < 0 ? 1 : -1);
  }
  draw(event.buttons);
});
addEventListener("mouseup", (event) => {
  if (active) spent = true;
  if (!(event.buttons & 3)) active = false;
  draw(event.buttons);
});
