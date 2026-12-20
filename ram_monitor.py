"""Monitor simples de RAM usada pelo Roblox no Windows.

Integração na NOVA:
    from ram_monitor import get_roblox_memory

    info = get_roblox_memory()
    # info["ram_mb"], info["process_count"], info["status"]

Dependência: pip install psutil
A leitura considera todos os processos RobloxPlayerBeta.exe encontrados.
"""
from __future__ import annotations

try:
    import psutil
except ImportError:  # mensagem clara se a dependência não estiver instalada
    psutil = None


def get_roblox_memory() -> dict:
    """Retorna o uso de memória residente (RAM) de todos os processos Roblox."""
    if psutil is None:
        return {
            "ram_mb": None,
            "process_count": 0,
            "status": "psutil não instalado",
            "error": "Instale com: pip install psutil",
        }

    total_bytes = 0
    count = 0
    for proc in psutil.process_iter(["name", "memory_info"]):
        try:
            name = (proc.info.get("name") or "").lower()
            if name == "robloxplayerbeta.exe":
                mem = proc.info.get("memory_info")
                if mem:
                    total_bytes += mem.rss
                    count += 1
        except (psutil.NoSuchProcess, psutil.AccessDenied, psutil.ZombieProcess):
            continue

    if count == 0:
        return {
            "ram_mb": 0.0,
            "process_count": 0,
            "status": "Roblox não encontrado",
        }

    return {
        "ram_mb": round(total_bytes / (1024 * 1024), 1),
        "process_count": count,
        "status": "Monitorando",
    }


if __name__ == "__main__":
    import time

    print("Monitor de RAM do Roblox — Ctrl+C para sair")
    try:
        while True:
            data = get_roblox_memory()
            if data["ram_mb"] is None:
                print(data["error"])
                break
            if data["process_count"]:
                print(f'Roblox: {data["ram_mb"]:.1f} MB RAM '
                      f'({data["process_count"]} processo(s))')
            else:
                print("Roblox não está aberto.")
            time.sleep(2)
    except KeyboardInterrupt:
        print("\nMonitor encerrado.")
