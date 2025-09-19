#!/bin/bash
set -e

ROOT_DIR="task-queue-showcase"
if [ -d "$ROOT_DIR" ]; then
  echo "Directory $ROOT_DIR already exists. Remove or rename it and re-run."
  exit 1
fi

mkdir -p $ROOT_DIR/backend
mkdir -p $ROOT_DIR/frontend/src

cat > $ROOT_DIR/backend/task_manager.py <<'PYTM'
# Python port of the enhanced TaskManager (thread-safe)
from dataclasses import dataclass
import threading
import heapq
import itertools
from typing import Dict, Tuple, List

@dataclass(order=True)
class Entry:
    # heapq is a min-heap; we invert priority to emulate max-heap behaviour
    sort_index: Tuple[int,int]
    priority: int
    version: int
    task_id: int

class TaskManager:
    def __init__(self, init_tasks: List[List[int]] = None):
        self._heap: List[Entry] = []
        self._task_priority: Dict[int,int] = {}
        self._task_owner: Dict[int,int] = {}
        self._task_version: Dict[int,int] = {}
        self._lock = threading.Lock()
        self._global_version = itertools.count(1)
        if init_tasks:
            for u,t,p in init_tasks:
                self.add(u,t,p)

    def _push(self, priority:int, version:int, task_id:int):
        # For max-heap: use (-priority, -version) as sort key
        sort_key = (-priority, -version)
        heapq.heappush(self._heap, Entry(sort_key, priority, version, task_id))

    def add(self, user_id:int, task_id:int, priority:int):
        with self._lock:
            ver = next(self._global_version)
            self._task_owner[task_id] = user_id
            self._task_priority[task_id] = priority
            self._task_version[task_id] = ver
            self._push(priority, ver, task_id)

    def edit(self, task_id:int, new_priority:int):
        with self._lock:
            if task_id not in self._task_owner:
                self._task_owner[task_id] = -1
            ver = next(self._global_version)
            self._task_priority[task_id] = new_priority
            self._task_version[task_id] = ver
            self._push(new_priority, ver, task_id)

    def rmv(self, task_id:int):
        with self._lock:
            if task_id in self._task_version:
                self._task_version[task_id] = -1
                self._task_priority[task_id] = -10**9

    def _pop_valid(self):
        while self._heap:
            entry = heapq.heappop(self._heap)
            tid = entry.task_id
            ver = entry.version
            if tid not in self._task_version:
                continue
            if self._task_version[tid] != ver:
                continue
            return entry
        return None

    def execTop(self) -> Tuple[int,int]:
        with self._lock:
            e = self._pop_valid()
            if not e:
                return (-1,-1)
            tid = e.task_id
            owner = self._task_owner.get(tid, -1)
            # mark removed
            self._task_version[tid] = -1
            self._task_priority[tid] = -10**9
            return (owner, tid)

    def peekTop(self) -> Tuple[int,int,int]:
        with self._lock:
            # Clean stale entries lazily
            while self._heap:
                e = self._heap[0]
                if self._task_version.get(e.task_id, -1) == e.version:
                    return (self._task_owner.get(e.task_id, -1), e.task_id, e.priority)
                heapq.heappop(self._heap)
            return (-1,-1,-10**9)

    def listUserTasks(self, user_id:int) -> List[Tuple[int,int]]:
        with self._lock:
            out = []
            for tid, owner in self._task_owner.items():
                if owner == user_id and self._task_version.get(tid, -1) != -1:
                    out.append((tid, self._task_priority.get(tid, -10**9)))
            out.sort(key=lambda x: x[1], reverse=True)
            return out

    def activeCount(self) -> int:
        with self._lock:
            return sum(1 for v in self._task_version.values() if v != -1)
PYTM

cat > $ROOT_DIR/backend/main.py <<'PYMAIN'
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel
from typing import Optional, List
from fastapi.middleware.cors import CORSMiddleware
from task_manager import TaskManager

app = FastAPI(title="Priority Task Queue")

# allow local frontend (vite) connection
app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:5173"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# initialize
tm = TaskManager()

class TaskIn(BaseModel):
    userId: int
    taskId: int
    priority: int

class EditIn(BaseModel):
    priority: int

@app.post("/tasks")
def add_task(payload: TaskIn):
    tm.add(payload.userId, payload.taskId, payload.priority)
    return {"status":"ok"}

@app.patch("/tasks/{task_id}")
def edit_task(task_id: int, payload: EditIn):
    tm.edit(task_id, payload.priority)
    return {"status":"ok"}

@app.delete("/tasks/{task_id}")
def delete_task(task_id: int):
    tm.rmv(task_id)
    return {"status":"ok"}

@app.get("/tasks/peek")
def peek_top():
    owner, tid, pr = tm.peekTop()
    return {"owner": owner, "taskId": tid, "priority": pr}

@app.post("/tasks/exec")
def exec_top():
    owner, tid = tm.execTop()
    if owner == -1:
        raise HTTPException(status_code=404, detail="No tasks available")
    return {"owner": owner, "taskId": tid}

@app.get("/tasks/user/{user_id}")
def user_tasks(user_id: int):
    return {"tasks": tm.listUserTasks(user_id)}

@app.get("/stats")
def stats():
    return {"active": tm.activeCount()}
PYMAIN

cat > $ROOT_DIR/backend/requirements.txt <<'REQ'
fastapi
uvicorn[standard]
pydantic
REQ

cat > $ROOT_DIR/backend/Dockerfile <<'DOCKERB'
FROM python:3.11-slim
WORKDIR /app
COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt
COPY . /app
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]
DOCKERB

cat > $ROOT_DIR/frontend/package.json <<'PKGJSON'
{
  "name": "task-queue-ui",
  "version": "0.0.1",
  "scripts": {
    "dev": "vite",
    "build": "vite build",
    "preview": "vite preview --port 5173"
  },
  "dependencies": {
    "react": "18.2.0",
    "react-dom": "18.2.0",
    "axios": "1.4.0"
  },
  "devDependencies": {
    "vite": "5.0.0",
    "@vitejs/plugin-react": "4.0.0"
  }
}
PKGJSON

cat > $ROOT_DIR/frontend/index.html <<'IDX'
<!doctype html>
<html>
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>Priority Task Queue</title>
  </head>
  <body>
    <div id="root"></div>
    <script type="module" src="/src/main.jsx"></script>
  </body>
</html>
IDX

cat > $ROOT_DIR/frontend/src/main.jsx <<'MAINJS'
import React from 'react'
import { createRoot } from 'react-dom/client'
import App from './App'

createRoot(document.getElementById('root')).render(<App />)
MAINJS

cat > $ROOT_DIR/frontend/src/App.jsx <<'APPJS'
import React, {useEffect, useState} from 'react'
import axios from 'axios'

const API = (path) => `http://localhost:8000${path}`

export default function App(){
  const [owner, setOwner] = useState('1')
  const [taskId, setTaskId] = useState('100')
  const [priority, setPriority] = useState('10')
  const [peek, setPeek] = useState(null)
  const [active, setActive] = useState(0)

  async function refresh(){
    try{
      const p = await axios.get(API('/tasks/peek'))
      setPeek(p.data)
      const s = await axios.get(API('/stats'))
      setActive(s.data.active)
    }catch(err){
      setPeek(null)
    }
  }

  useEffect(()=>{ refresh(); const t = setInterval(refresh, 2000); return ()=>clearInterval(t); }, [])

  async function addTask(e){
    e.preventDefault()
    await axios.post(API('/tasks'), { userId: Number(owner), taskId: Number(taskId), priority: Number(priority) })
    setTaskId(String(Number(taskId)+1))
    refresh()
  }

  async function execTop(){
    try{
      const res = await axios.post(API('/tasks/exec'))
      alert(`Executed task ${res.data.taskId} owned by ${res.data.owner}`)
      refresh()
    }catch(err){
      alert('No tasks to execute')
      refresh()
    }
  }

  return (
    <div style={{fontFamily:'Arial', padding:20}}>
      <h1>Priority Task Queue — Showcase</h1>
      <div style={{display:'flex', gap:20}}>
        <div style={{flex:1, border:'1px solid #ddd', padding:12, borderRadius:8}}>
          <h3>Add Task</h3>
          <form onSubmit={addTask}>
            <div>
              <label>User ID: </label>
              <input value={owner} onChange={e=>setOwner(e.target.value)} />
            </div>
            <div>
              <label>Task ID: </label>
              <input value={taskId} onChange={e=>setTaskId(e.target.value)} />
            </div>
            <div>
              <label>Priority: </label>
              <input value={priority} onChange={e=>setPriority(e.target.value)} />
            </div>
            <div style={{marginTop:8}}>
              <button type="submit">Add</button>
              <button type="button" onClick={execTop} style={{marginLeft:8}}>Exec Top</button>
            </div>
          </form>
          <div style={{marginTop:12}}>
            <strong>Peek Top:</strong>
            <pre>{peek ? JSON.stringify(peek, null, 2) : 'No tasks'}</pre>
            <strong>Active:</strong> {active}
          </div>
        </div>

        <div style={{flex:1, border:'1px solid #ddd', padding:12, borderRadius:8}}>
          <h3>Quick Actions</h3>
          <p>Use UI or call endpoints directly (e.g., Postman) to edit/remove tasks.</p>
          <p>Endpoints: <code>POST /tasks</code>, <code>PATCH /tasks/:id</code>, <code>DELETE /tasks/:id</code>, <code>POST /tasks/exec</code></p>
        </div>
      </div>

      <div style={{marginTop:20}}>
        <p>Tip: open the browser console + network tab to observe API calls, or run multiple browser windows to simulate workers adding/executing tasks.</p>
      </div>
    </div>
  )
}
APPJS

cat > $ROOT_DIR/frontend/Dockerfile <<'FD'
FROM node:20-alpine as build
WORKDIR /app
COPY package.json package-lock.json* ./
# Use legacy-peer-deps to avoid dependency resolution conflicts inside Docker build
RUN npm install --legacy-peer-deps
COPY . .
RUN npm run build

FROM nginx:alpine
COPY --from=build /app/dist /usr/share/nginx/html
EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
FD

cat > $ROOT_DIR/docker-compose.yml <<'DC'
services:
  backend:
    build: ./backend
    ports:
      - "8000:8000"
  frontend:
    build: ./frontend
    ports:
      - "5173:80"
DC

cat > $ROOT_DIR/README.md <<'RMD'
# Task Queue Showcase

## Quick start (requires Docker + Docker Compose)
1. From repository root:
   docker compose up --build

2. Access:
   - Frontend UI: http://localhost:5173
   - Backend OpenAPI docs: http://localhost:8000/docs

## Files created
- backend/: FastAPI backend + TaskManager
- frontend/: Vite + React UI
- docker-compose.yml
RMD

echo "Created folder '$ROOT_DIR' with project files."
echo "Run: cd $ROOT_DIR && docker compose up --build"
