#Requires AutoHotkey v2.0

class StateManager {
	static _slices := Map()
	static _subscribers := Map()
	static _router := ""

	static Init(router := "") {
		if (router)
			this._router := router
	}

	static RegisterSlice(sliceName, initialData) {
		m := Map()
		if (Type(initialData) == "Map") {
			for k, v in initialData
				m[k] := v
		} else if (IsObject(initialData)) {
			for k, v in initialData.OwnProps()
				m[k] := v
		}
		this._slices[sliceName] := m
		if !this._subscribers.Has(sliceName)
			this._subscribers[sliceName] := []

		if (this._router && m.Count > 0) {
			this._router.SendState(sliceName, m)
		}
		return m
	}

	static Get(sliceName, key := "", defaultVal := "") {
		if !this._slices.Has(sliceName)
			return defaultVal
		slice := this._slices[sliceName]
		if (key == "")
			return slice.Clone()
		return slice.Has(key) ? slice[key] : defaultVal
	}

	static Set(sliceName, key, value, broadcast := true) {
		if !this._slices.Has(sliceName)
			this._slices[sliceName] := Map()
		slice := this._slices[sliceName]
		slice[key] := value

		this._notify(sliceName, key, value, slice)

		if (broadcast && this._router) {
			delta := Map(key, value)
			this._router.SendState(sliceName, delta)
		}
		return value
	}

	static Update(sliceName, patchMap, broadcast := true) {
		if !this._slices.Has(sliceName)
			this._slices[sliceName] := Map()
		slice := this._slices[sliceName]

		changed := Map()
		if (Type(patchMap) == "Map") {
			for k, v in patchMap {
				slice[k] := v
				changed[k] := v
				this._notify(sliceName, k, v, slice)
			}
		} else if (IsObject(patchMap)) {
			for k, v in patchMap.OwnProps() {
				slice[k] := v
				changed[k] := v
				this._notify(sliceName, k, v, slice)
			}
		}

		if (broadcast && this._router && changed.Count > 0) {
			this._router.SendState(sliceName, changed)
		}
		return slice
	}

	static Subscribe(sliceName, callback) {
		if !this._subscribers.Has(sliceName)
			this._subscribers[sliceName] := []
		this._subscribers[sliceName].Push(callback)
	}

	static GetAll() {
		all := Map()
		for sliceName, sliceMap in this._slices {
			all[sliceName] := sliceMap.Clone()
		}
		return all
	}

	static _notify(sliceName, key, value, fullSlice) {
		if !this._subscribers.Has(sliceName)
			return
		for cb in this._subscribers[sliceName] {
			try cb.Call(sliceName, key, value, fullSlice)
		}
	}
}