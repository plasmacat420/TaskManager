# 🚀 Priority Task Queue Showcase

A full-stack demo project showcasing a **Priority Task Queue system** built with:

- **Backend** → [FastAPI](https://fastapi.tiangolo.com/) (Python) for API and task management  
- **Frontend** → [React + Vite](https://vitejs.dev/) for UI  
- **Queue Simulation** → Implements task creation, assignment, and priority handling  
- **Dockerized** → Runs easily with Docker Compose  

This project demonstrates how to **enqueue, prioritize, and process tasks** in a simple distributed system.

---

## ✨ Features

- 📌 **Task Management**: Add, view, and manage tasks via API or UI  
- ⚡ **Priority Queue**: Tasks are ordered and processed by priority  
- 🔍 **Interactive API Docs**: Explore backend endpoints via Swagger UI  
- 🖥️ **Modern Frontend**: Built with React + Vite, served via Nginx  
- 🐳 **Fully Dockerized**: One command to start everything  

---

## 🛠️ Tech Stack

- **Backend**: FastAPI, Uvicorn, Python 3.11  
- **Frontend**: React, Vite, Nginx  
- **Containerization**: Docker, Docker Compose  

---

## ▶️ Getting Started

### 1. Clone the Repository
```bash
git clone https://github.com/<your-username>/task-queue-showcase.git
cd task-queue-showcase
2. Start Services with Docker
Make sure Docker Desktop is running, then:

bash
Copy code
docker compose up --build
3. Access the Applications
Frontend UI → http://localhost:5173

Backend API Docs (Swagger) → http://localhost:8000/docs

🧩 Project Structure
bash
Copy code
task-queue-showcase/
│── backend/            # FastAPI backend
│   ├── main.py         # API entry point
│   └── requirements.txt
│
│── frontend/           # React + Vite frontend
│   ├── src/            # React components
│   └── package.json
│
│── docker-compose.yml  # Orchestrates backend + frontend
│── README.md           # Project documentation
📚 Example Workflow
Open the frontend UI and submit a new task.

Task is sent to the backend API.

The priority queue ensures higher priority tasks are processed first.

Track results in the API docs or frontend.

🤝 Contributing
Pull requests are welcome! For major changes, please open an issue first to discuss what you would like to change.
