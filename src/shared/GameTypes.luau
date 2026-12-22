--!strict
-- src/shared/GameTypes.luau
-- Kiểu dữ liệu nghiêm ngặt cho Game 13: Micro-World: Toy Room

export type LangCode = "en" | "vi"
export type SurvivalPhase = "SCAVENGE" | "VACUUM_WARNING" | "ESCAPED"

export type PartItemState = {
	id: string,
	nameEn: string,
	nameVi: string,
	collected: boolean,
}

export type PlayerSnapshot = {
	coins: number,
	escapes: number,
	hp: number,
	grappleCooldown: number,
	bandCooldown: number,
	upgrades: { [string]: number },
	dailyQuestProgress: number,
	dailyQuestGoal: number,
	dailyQuestClaimed: boolean,
}

export type StatePayload = {
	phase: SurvivalPhase,
	phaseTimer: number,
	collectedCount: number,
	totalParts: number,
	vacuumActive: boolean,
	catDistractedSec: number,
	parts: { PartItemState },
	playerData: PlayerSnapshot,
	bannerEn: string,
	bannerVi: string,
}

return {}
