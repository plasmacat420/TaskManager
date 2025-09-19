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
