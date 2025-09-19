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
