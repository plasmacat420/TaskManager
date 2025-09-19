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
