#Requires AutoHotkey v2.0
#Include lib/JSON.ahk

CoordMode "Mouse", "Screen"
global IsBusy := false
username := EnvGet("USERNAME")
ConfigsDir := "C:\Users\" username "\AppData\Local\Microsoft\PowerToys\FancyZones\"

GetPriorityGridLayout(ZoneCount) {
	#Include priority_grid.ahk
	return PriorityGridLayouts[ZoneCount]
}

GetDefaultGrid(Type, ZoneCount) {
	if Type = "priority-grid" and ZoneCount > 10 {
		Type := "grid"
	}
	switch Type {
		case "grid":
			Rows := 1
			While (Floor(ZoneCount / Rows)) >= Rows {
				Rows += 1
			}
			Rows -= 1
			Columns := Floor(ZoneCount / Rows)
			if (Mod(ZoneCount, Rows)) != 0 {
				Columns += 1
			}
		case "columns":
			Columns := ZoneCount
			Rows := 1
		case "rows":
			Rows := ZoneCount
			Columns := 1
		case "priority-grid":
			return GetPriorityGridLayout(ZoneCount)
	}
	RowsPercentage := []
	RowPercentage := Floor(10000 / Rows)
	Loop Rows
		RowsPercentage.Push(RowPercentage)
	ColumnsPercentage := []
	ColumnPercentage := Floor(10000 / Columns)
	Loop Columns
		ColumnsPercentage.Push(ColumnPercentage)

	CellChildMap := []
	CellNumber := 0
	Loop Rows {
		Row := A_Index
		CellChildMap.Push([])
		Loop Columns {
			CellChildMap[Row].Push(CellNumber)
			if CellNumber < ZoneCount - 1 {
				CellNumber += 1
			}
		}
	}
	LayoutInfo := Map("rows", Rows, "columns", Columns, "rows-percentage", RowsPercentage, "columns-percentage", ColumnsPercentage, "cell-child-map", CellChildMap)
	return LayoutInfo
}

PercentToPixel(Percents, Resolution) {
	Pixels := Integer(Percents / 10000 * Resolution)
	Return Pixels
}
GetShiftDragSetting() {
	SettingsJson := FileRead(ConfigsDir "settings.json")
	Return JSON.parse(SettingsJson)["properties"]["fancyzones_shiftDrag"]["value"]
}

ReadConfigs() {
	EditorParametersJson := FileRead(ConfigsDir "editor-parameters.json")
	AppliedLayoutsJson := FileRead(ConfigsDir "applied-layouts.json")
	CustomLayoutsJson := FileRead(ConfigsDir "custom-layouts.json")
	return {
		EditorParameters: JSON.parse(EditorParametersJson),
		AppliedLayouts: JSON.parse(AppliedLayoutsJson)["applied-layouts"],
		CustomLayouts: JSON.parse(CustomLayoutsJson)["custom-layouts"]
	}

}
GetActiveMonitors(EditorParameters) {
	ActiveMonitors := Map()
	for monitor in EditorParameters["monitors"] {
		ActiveMonitors[monitor["monitor-instance-id"]] := Map(
			"serial-number",
			monitor["monitor-serial-number"],
			"monitor-number",
			monitor["monitor-number"]
		)
	}
	return ActiveMonitors

}

GetLayoutsPerMonitor(AppliedLayouts, ActiveMonitors) {
	LayoutsPerMonitor := Map()
	for layout in AppliedLayouts {
		MonitorInstance := layout["device"]["monitor-instance"]
		if ActiveMonitors.Has(MonitorInstance) and layout["device"]["serial-number"] == ActiveMonitors[MonitorInstance]["serial-number"] {
			MonNumber := Integer(ActiveMonitors[MonitorInstance]["monitor-number"])
			LayoutsPerMonitor[MonNumber] := Map(
				"LayoutType",
				layout['applied-layout']['type'],
				"LayoutUUID",
				layout['applied-layout']['uuid'],
				"ZoneCount",
				layout['applied-layout']['zone-count'],
				"SerialNumber",
				layout['device']['serial-number']
			)
		}
	}
	Return LayoutsPerMonitor

}

GetZonesBoundaries(CustomLayouts, LayoutsPerMonitor) {
	ZonesPerMonitor := Map()
	for MonitorID, LayoutInfo in LayoutsPerMonitor {
		LayoutType := LayoutInfo["LayoutType"]
		if LayoutType == "custom" {
			for LayoutParams in CustomLayouts {
				if LayoutParams["uuid"] == LayoutInfo["LayoutUUID"] and LayoutParams["type"] == "grid" {
					GridLayout := LayoutParams["info"]
					break
				}
			}
		} else {
			GridLayout := GetDefaultGrid(LayoutType, LayoutInfo["ZoneCount"])
		}
		ZonesPerMonitor[MonitorID] := LayoutToZones(GridLayout, MonitorID)
	}
	return ZonesPerMonitor
}

BoundariesToTargets(ZonesPerMonitor) {
	ZonesTargets := Map()
	for MonitorID, Zones in ZonesPerMonitor {
		ZonesTargets[MonitorID] := Map()
		for ZoneID, Boundaries in Zones {
			Target := ZoneCenter(Boundaries)
			ZonesTargets[MonitorID].Set(ZoneID, Target)
		}
	}
	return ZonesTargets
}

GetZonesTargets() {
	Configs := ReadConfigs()
	ActiveMonitors := GetActiveMonitors(Configs.EditorParameters)
	LayoutsPerMonitor := GetLayoutsPerMonitor(Configs.AppliedLayouts, ActiveMonitors)
	ZonesPerMonitor := GetZonesBoundaries(Configs.CustomLayouts, LayoutsPerMonitor)
	return BoundariesToTargets(ZonesPerMonitor)
}

LayoutToZones(LayoutInfo, MonitorID) {
	MonitorGetWorkArea MonitorID, &WL, &WT, &WR, &WB
	RowsPercentage := LayoutInfo["rows-percentage"]
	ColumnsPercentage := LayoutInfo["columns-percentage"]
	CellChildMap := LayoutInfo["cell-child-map"]

	Rows := LayoutInfo["rows"]
	Columns := LayoutInfo["columns"]

	PrevY := 0
	PrevX := 0
	CurX := 0
	CurY := 0

	Zones := Map()

	Loop Rows {
		Row := A_Index
		CurY += RowsPercentage[Row]
		Loop Columns {
			Column := A_Index
			CurrentZone := CellChildMap[Row][Column]
			CurX += ColumnsPercentage[Column]

			if !(Zones.Has(CurrentZone)) {
				Zones[CurrentZone] := Map(
					"Left",
					WL + PercentToPixel(PrevX, WR - WL),
					"Top",
					WT + PercentToPixel(PrevY, WB - WT),
				)
			}

			Zones[CurrentZone].Set("Right",
				WL + PercentToPixel(CurX, WR - WL),
				"Bottom",
				WT + PercentToPixel(CurY, WB - WT))
			PrevX := CurX
		}

		CurX := 0
		PrevX := 0
		PrevY := CurY
	}
	Return Zones
}

ZoneCenter(Boundaries) {
	Left := Boundaries["Left"]
	Right := Boundaries["Right"]
	Bottom := Boundaries["Bottom"]
	Top := Boundaries["Top"]
	CenterX := Left + (Right - Left) / 2
	CenterY := Top + (Bottom - Top) / 2
	return {
		X: CenterX,
		Y: CenterY
	}
}

WindowToZone(Target) {
	hwnd := WinExist("A")
	Delay := 20
	if ShiftDrag {
		Send "{Shift down}"
	}
	try {
		if WinGetMinMax("ahk_id " hwnd) != 0 {
			WinRestore "ahk_id " hwnd
			Sleep Delay
		}
		PostMessage 0x112, 0xF010, , , "ahk_id " hwnd ; Grab window
		Sleep Delay
		Click Target.X, Target.Y
	} finally {
		Send "{LButton up}"
		if ShiftDrag {
			Sleep Delay
			Send "{Shift up}"
		}
	}
}

MouseToZone(Target) {
	MouseMove Target.X, Target.Y
	MouseGetPos , , &WinID
	If WinID {
		WinActivate WinID
	}
}

ZoneHandler(GlobalZoneID, Action, *) {
	Monitor := GlobalZoneID[1]
	ZoneID := GlobalZoneID[2] - 1
	global IsBusy
	if IsBusy
		return
	IsBusy := true
	try {
		try {
			TargetsPerMonitor := ZonesTargets.Get(Monitor)
		} catch {
			MsgBox "No monitor " Monitor " or layout for monitor " Monitor " is unsupported"
			return
		}
		try {
			ZoneTarget := TargetsPerMonitor.Get(ZoneID)
		} catch {
			MsgBox "No zone " ZoneID + 1 " for monitor " Monitor
			return
		}
		switch Action {
			case "Move":
				WindowToZone(ZoneTarget)
			case "Select":
				MouseToZone(ZoneTarget)
		}
	} finally {
		IsBusy := false
	}
}

RegisterHotkeys(Hotkeys, ZonesMapping) {
	MoveKey := Hotkeys.MoveKey
	SelectKey := Hotkeys.SelectKey
	for Key, Zone in ZonesMapping {
		Hotkey MoveKey " & " Key, ZoneHandler.Bind(Zone, "Move")
		Hotkey SelectKey " & " Key, ZoneHandler.Bind(Zone, "Select")
	}
}

ZonesTargets := GetZonesTargets()
ShiftDrag := GetShiftDragSetting()
ZonesMapping := Map()
#Include conf.ahk
RegisterHotkeys(Hotkeys, ZonesMapping)
