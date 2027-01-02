--!strict
-- src/shared/GameTypes.luau
-- Kiểu dữ liệu nghiêm ngặt cho Game 13: Micro-World: Toy Room

export type LangCode = "en" | "vi"
export type RoomId = "BEDROOM" | "KITCHEN"
export type SurvivalPhase = "SCAVENGE" | "VACUUM_WARNING" | "ESCAPED"
export type CatState = "PATROL" | "STALK" | "POUNCE" | "RECOVER" | "DISTRACTED"

export type PartItemState = {
	id: string,
	nameEn: string,
	nameVi: string,
	collected: boolean,
}

export type QuestState = {
	id: string,
	progress: number,
	goal: number,
	reward: number,
	claimed: boolean,
}

export type PlayerSnapshot = {
	coins: number,
	escapes: number,
	hp: number,
	noise: number,
	grappleCooldown: number,
	bandCooldown: number,
	upgrades: { [string]: number },
	quests: { QuestState },
	ownedSkins: { [string]: boolean },
	equippedRope: string,
	equippedBackpack: string,
	achievements: { [string]: boolean },
	dailyReady: boolean,
	streak: number,
	loaded: boolean,
	inLobby: boolean,
	friendBonusPct: number,
	graphicsQuality: number,
}

export type StatePayload = {
	room: RoomId,
	phase: SurvivalPhase,
	phaseTimer: number,
	collectedCount: number,
	totalParts: number,
	vacuumActive: boolean,
	stoveHot: boolean,
	catState: CatState,
	catTargetUserId: number,
	catDistractedSec: number,
	catPounceActive: boolean,
	catPounceX: number,
	catPounceY: number,
	catPounceZ: number,
	goldButtonsLeft: number,
	parts: { PartItemState },
	playerData: PlayerSnapshot,
	bannerEn: string,
	bannerVi: string,
}

export type FxKind = "shake" | "flash" | "room" | "achievement" | "pounce_warn"

export type FxCue = {
	kind: FxKind,
	strength: number,
	textEn: string,
	textVi: string,
	x: number?,
	y: number?,
	z: number?,
	radius: number?,
}

return {}
