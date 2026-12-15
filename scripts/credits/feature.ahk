#Requires AutoHotkey v2.0

#Include "..\..\lib\state_manager.ahk"

class CreditsFeature {
    static Init(router) {
        initialMap := Map(
            "count", 0,
            "step", 1,
            "total_ops", 0,
            "last_updated", "Never",
            "_pid", DllCall("GetCurrentProcessId")
        )
        StateManager.RegisterSlice("credits", initialMap)
        StateManager.RegisterSlice("counter", initialMap)

        router.Register("credits:increment", ObjBindMethod(this, "OnIncrement"))
        router.Register("credits:decrement", ObjBindMethod(this, "OnDecrement"))
        router.Register("credits:set_step", ObjBindMethod(this, "OnSetStep"))
        router.Register("credits:reset", ObjBindMethod(this, "OnReset"))
        router.Register("credits:compute", ObjBindMethod(this, "OnCompute"))

        router.Register("test_counter:increment", ObjBindMethod(this, "OnIncrement"))
        router.Register("test_counter:decrement", ObjBindMethod(this, "OnDecrement"))
        router.Register("test_counter:set_step", ObjBindMethod(this, "OnSetStep"))
        router.Register("test_counter:reset", ObjBindMethod(this, "OnReset"))
        router.Register("test_counter:compute", ObjBindMethod(this, "OnCompute"))
    }

    static OnIncrement(payload, meta) {
        step := payload.Has("step") ? Integer(payload["step"]) : 1
        currCount := StateManager.Get("credits", "count", 0)
        currOps := StateManager.Get("credits", "total_ops", 0)

        newCount := currCount + step
        newOps := currOps + 1
        timeStr := A_Hour ":" A_Min ":" A_Sec

        updateMap := Map(
            "count", newCount,
            "total_ops", newOps,
            "last_updated", timeStr
        )
        StateManager.Update("credits", updateMap)
        StateManager.Update("counter", updateMap)

        return Map(
            "count", newCount,
            "total_ops", newOps,
            "last_updated", timeStr
        )
    }

    static OnDecrement(payload, meta) {
        step := payload.Has("step") ? Integer(payload["step"]) : 1
        currCount := StateManager.Get("credits", "count", 0)
        currOps := StateManager.Get("credits", "total_ops", 0)

        newCount := currCount - step
        newOps := currOps + 1
        timeStr := A_Hour ":" A_Min ":" A_Sec

        updateMap := Map(
            "count", newCount,
            "total_ops", newOps,
            "last_updated", timeStr
        )
        StateManager.Update("credits", updateMap)
        StateManager.Update("counter", updateMap)

        return Map(
            "count", newCount,
            "total_ops", newOps,
            "last_updated", timeStr
        )
    }

    static OnSetStep(payload, meta) {
        step := payload.Has("step") ? Integer(payload["step"]) : 1
        StateManager.Set("credits", "step", step)
        StateManager.Set("counter", "step", step)
        return Map("step", step)
    }

    static OnReset(payload, meta) {
        currOps := StateManager.Get("credits", "total_ops", 0)
        newOps := currOps + 1
        timeStr := A_Hour ":" A_Min ":" A_Sec

        updateMap := Map(
            "count", 0,
            "total_ops", newOps,
            "last_updated", timeStr
        )
        StateManager.Update("credits", updateMap)
        StateManager.Update("counter", updateMap)

        return Map("count", 0, "total_ops", newOps)
    }

    static OnCompute(payload, meta) {
        limit := payload.Has("limit") ? Integer(payload["limit"]) : 10000
        startTick := A_TickCount

        sieve := Buffer(limit + 1, 1)
        NumPut("char", 0, sieve, 0)
        NumPut("char", 0, sieve, 1)

        p := 2
        while (p * p <= limit) {
            if (NumGet(sieve, p, "char") == 1) {
                multiple := p * p
                while (multiple <= limit) {
                    NumPut("char", 0, sieve, multiple)
                    multiple += p
                }
            }
            p++
        }

        primesCount := 0
        loop limit + 1 {
            if (NumGet(sieve, A_Index - 1, "char") == 1)
                primesCount++
        }

        durationMs := A_TickCount - startTick
        return Map(
            "limit", limit,
            "primes_found", primesCount,
            "duration_ms", durationMs
        )
    }
}

TestCounterFeature := CreditsFeature
