function quotaLoad(account, now) {
    if (!account || !(account.updatedAt >= now - 1200)) return -1
    const windows = (account.windows || []).filter(w => w.resetsAt > now)
    return windows.length ? Math.max(...windows.map(w => w.utilization)) : -1
}

function nextAccount(accounts, active, now) {
    if (quotaLoad(active, now) < 0.95) return null
    return accounts.find(account => {
        if (account.pending || account.id === active.id) return false
        const load = quotaLoad(account, now)
        return load >= 0 && load < 0.95
    }) || null
}
