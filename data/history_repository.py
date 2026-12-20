"""JSON file-backed persistence repository for VitalAI consultation history."""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any


class HistoryRepository:
    """Loads and saves bounded consultation history records to a JSON file."""

    def __init__(self, history_file: Path, max_records: int = 50) -> None:
        self.history_file = history_file
        self.max_records = max_records

    def load(self) -> list[dict[str, Any]]:
        """Return persisted history records, or an empty list if missing/corrupt."""
        if not self.history_file.exists():
            return []
        try:
            raw = json.loads(self.history_file.read_text(encoding="utf-8"))
            return raw if isinstance(raw, list) else []
        except Exception:
            return []

    def save(self, records: list[dict[str, Any]]) -> None:
        """Persist up to max_records entries as indented UTF-8 JSON."""
        self.history_file.parent.mkdir(parents=True, exist_ok=True)
        self.history_file.write_text(
            json.dumps(records[: self.max_records], indent=2),
            encoding="utf-8",
        )
