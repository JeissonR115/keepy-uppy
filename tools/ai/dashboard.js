"use strict";

const HISTORY_LIMIT = 50;
const history = [];
const reasonLabels = {
  approach: "Move toward the nearest predicted balloon point",
  return: "Position for a return on the current turn",
  jump: "Jump is available for this elevated intercept",
  dash: "Dash is available for this distant intercept",
  safe: "Already at a safe recovery position",
  home: "Recover toward the controlled player's serve position",
  retreat: "Retreat while the opponent has the turn",
  serve: "Wait for the first touch",
  hold: "Hold position",
  other: "Do not touch while the opponent has the turn",
  unarmed: "Balloon contacts are not armed",
  uncertain: "Trajectory is uncertain; avoid a risky touch",
  no_jump: "Jump is not needed for this target",
  airborne: "Jump requires the player to be grounded",
  release: "Release jump before another jump press",
  no_dash: "Dash is unavailable or not needed",
  cooldown: "Dash is cooling down",
};
let lastSequence = null;
let lastSessionId = null;
let lastReceivedAt = null;

function value(value) {
  if (value === null || value === undefined) return "Unavailable";
  if (typeof value === "number") return Number.isInteger(value) ? String(value) : value.toFixed(2);
  return String(value);
}

function vector(value) {
  return Array.isArray(value) ? `(${value.map((part) => Number(part).toFixed(1)).join(", ")})` : "Unavailable";
}

function reason(value) {
  return reasonLabels[value] || value || "Unavailable";
}

function renderList(id, entries) {
  const list = document.getElementById(id);
  list.replaceChildren();
  for (const [label, content] of entries) {
    const term = document.createElement("dt");
    const detail = document.createElement("dd");
    term.textContent = label;
    detail.textContent = value(content);
    list.append(term, detail);
  }
}

function renderCandidates(candidates) {
  const root = document.getElementById("candidates");
  root.replaceChildren();
  if (!Array.isArray(candidates) || candidates.length === 0) {
    root.textContent = "Unavailable";
    return;
  }
  const table = document.createElement("table");
  const header = document.createElement("tr");
  for (const name of ["Action", "Score", "Legal", "Reason"]) {
    const cell = document.createElement("th");
    cell.textContent = name;
    header.append(cell);
  }
  table.append(header);
  for (const candidate of candidates) {
    const row = document.createElement("tr");
    for (const item of [candidate[0], candidate[1], candidate[2], reason(candidate[3])]) {
      const cell = document.createElement("td");
      cell.textContent = value(item);
      row.append(cell);
    }
    table.append(row);
  }
  root.append(table);
}

function drawArena(snapshot) {
  const canvas = document.getElementById("arena");
  const context = canvas.getContext("2d");
  context.clearRect(0, 0, canvas.width, canvas.height);
  const bounds = snapshot.match.bounds;
  if (!Array.isArray(bounds) || bounds.length !== 4 || bounds[2] <= 0 || bounds[3] <= 0) return;
  const margin = 18;
  const scale = Math.min((canvas.width - margin * 2) / bounds[2], (canvas.height - margin * 2) / bounds[3]);
  const point = (position) => [
    margin + (position[0] - bounds[0]) * scale,
    canvas.height - margin - (position[1] - bounds[1]) * scale,
  ];
  context.strokeStyle = "#637587";
  context.strokeRect(margin, margin, bounds[2] * scale, bounds[3] * scale);
  for (const [key, color, label] of [["p1", "#66b3ff", "P1"], ["p2", "#ffcb6b", "P2"]]) {
    const position = snapshot.players[key][0];
    const [x, y] = point(position);
    context.fillStyle = color;
    context.beginPath();
    context.arc(x, y, 7, 0, Math.PI * 2);
    context.fill();
    context.fillText(label, x + 9, y + 4);
  }
  const trajectory = snapshot.prediction.samples;
  if (trajectory.length) {
    context.strokeStyle = "#bc8cff";
    context.setLineDash([4, 4]);
    context.beginPath();
    trajectory.forEach((sample, index) => {
      const [x, y] = point(sample[1]);
      if (index === 0) context.moveTo(x, y);
      else context.lineTo(x, y);
    });
    context.stroke();
    context.setLineDash([]);
  }
  const [ballX, ballY] = point(snapshot.balloon.position);
  context.fillStyle = "#f7768e";
  context.beginPath();
  context.arc(ballX, ballY, 5, 0, Math.PI * 2);
  context.fill();
}

function appendHistory(snapshot, receivedAt) {
  if (snapshot.sid === lastSessionId && snapshot.seq === lastSequence) return;
  if (snapshot.sid !== lastSessionId) {
    lastSessionId = snapshot.sid;
    lastSequence = null;
  }
  lastSequence = snapshot.seq;
  lastReceivedAt = receivedAt;
  history.unshift(
    `#${snapshot.seq} · tick ${snapshot.match.tick} · ${snapshot.policy.selected.intent || "no decision"} · ${new Date(receivedAt).toLocaleTimeString()}`
  );
  history.length = Math.min(history.length, HISTORY_LIMIT);
  const list = document.getElementById("history");
  list.replaceChildren();
  for (const entry of history) {
    const item = document.createElement("li");
    item.textContent = entry;
    list.append(item);
  }
}

function renderState(result) {
  const connection = document.getElementById("connection");
  connection.textContent = result.state;
  connection.className = `status ${result.state}`;
  const snapshot = result.snapshot;
  if (!snapshot) {
    document.getElementById("meta").textContent = "No valid telemetry received";
    return;
  }

  const receivedAt = result.received_at_unix_ms || Date.now();
  appendHistory(snapshot, receivedAt);
  document.getElementById("meta").textContent =
    `session ${snapshot.sid} · sequence ${snapshot.seq} · ${value(result.age_ms)} ms old`;
  renderList("match", [
    ["State / mode", `${snapshot.match.state} / ${snapshot.match.mode}`],
    ["Arena / round", `${snapshot.match.arena} / ${snapshot.match.round}`],
    ["Expected toucher", snapshot.match.turn],
    ["Score P1–P2", snapshot.match.score.join(" – ")],
    ["Sets P1–P2", snapshot.match.sets.join(" – ")],
    ["P1 position / velocity", `${vector(snapshot.players.p1[0])} / ${vector(snapshot.players.p1[1])}`],
    ["P2 position / velocity", `${vector(snapshot.players.p2[0])} / ${vector(snapshot.players.p2[1])}`],
    ["Balloon position / velocity", `${vector(snapshot.balloon.p)} / ${vector(snapshot.balloon.v)}`],
  ]);
  const selected = snapshot.policy.selected;
  renderList("policy", [
    ["AI status", snapshot.status],
    ["Current proposal", selected.intent],
    ["Reason", reason(selected.reason)],
    ["Selected utility", selected.score],
    ["Command axes", selected.command ? `${selected.command[0]}, ${selected.command[1]}` : null],
    ["Next intent", snapshot.policy.next_available ? snapshot.policy.next : "Not exposed by this policy"],
    ["Difficulty / style", `${snapshot.policy.diff} / ${snapshot.policy.style}`],
    ["Policy / model", `${snapshot.policy.kind} / ${snapshot.policy.model}`],
  ]);
  renderCandidates(snapshot.policy.candidates);
  renderList("prediction", [
    ["Status", snapshot.prediction.status],
    ["Nature", "Derived estimate; not an engine collision/outcome"],
    ["Source physics tick", snapshot.prediction.source_tick],
    ["Stop reason", snapshot.prediction.stop],
    ["Samples", snapshot.prediction.samples.length],
  ]);
  const rates = snapshot.rival.rates;
  renderList("rival", snapshot.rival.available && Array.isArray(rates) ? [
    ["Samples", snapshot.rival.n],
    ["Movement left / idle / right", rates.slice(0, 3).map((item) => item.toFixed(2)).join(" / ")],
    ["Position left / center / right", rates.slice(3, 6).map((item) => item.toFixed(2)).join(" / ")],
    ["Jump / dash / balloon response", rates.slice(6).map((item) => item.toFixed(2)).join(" / ")],
  ] : [["Estimate", "Unavailable"]]);
  renderList("performance", [
    ["Decision latency", snapshot.policy.latency_usec === null ? "Unavailable" : `${snapshot.policy.latency_usec} µs`],
    ["Inference / transport", "Not applicable for in-process heuristic"],
    ["Action age (physics ticks)", snapshot.policy.decision_tick === null ? "Unavailable" : snapshot.match.tick - snapshot.policy.decision_tick],
    ["Telemetry age", `${value(result.age_ms)} ms`],
    ["Last browser update", lastReceivedAt ? new Date(lastReceivedAt).toLocaleTimeString() : "Unavailable"],
  ]);
  drawArena(snapshot);
}

async function poll() {
  try {
    const response = await fetch("/api/latest", { cache: "no-store" });
    if (!response.ok) throw new Error(`HTTP ${response.status}`);
    renderState(await response.json());
  } catch (error) {
    const connection = document.getElementById("connection");
    connection.textContent = "disconnected";
    connection.className = "status disconnected";
    document.getElementById("meta").textContent = String(error);
  }
}

poll();
setInterval(poll, 500);
