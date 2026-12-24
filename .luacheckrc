-- luacheck settings for the Encore addons (WoW Forever, Lua 5.1). tools/check.py runs luacheck with this file
-- before every pull request and release, so an accidental global or a dead local fails the check.
--
-- Globals we may set: our SavedVariables, slash commands and the AddOn compartment handler. StaticPopupDialogs,
-- SlashCmdList and ColorPickerFrame are Blizzard's: we may add or change their fields, never replace the table
-- itself (writing a Blizzard global, even as X = X or {}, taints it; see PR #165).
-- read_globals lists the WoW API and other addons' globals the code reads today. A new one fails the check on
-- purpose: add it here after making sure it is a real game or addon global, not a typo or a missing "local".
std = "lua51"
max_line_length = false
self = false          -- methods don't have to use self
unused_args = false   -- event handlers take arguments they don't need
unused_secondaries = false
exclude_files = { "tools/**", ".luacheckrc" }

globals = {
    "EncoreEssentialsDB", "EncoreProfessionsDB", "EncorePvPDB", "EncoreQoLDB", "EncoreQoLProfDB",
    "EncoreStonksDB", "SLASH_ENCOREESSENTIALS1",
    "SLASH_ENCOREPROFESSIONS1", "SLASH_ENCOREPROFESSIONS2", "SLASH_ENCOREPVP1", "SLASH_ENCOREPVP2", "EncoreFarmDB", "SLASH_ENCOREFARM1", "SLASH_ENCOREFARM2",
    "SLASH_ENCOREQOL1", "SLASH_ENCOREQOL2", "SLASH_ENCORESTONKS1", "SLASH_ENCORESTONKSSYNC1",
    "EncoreEssentials_OnAddonCompartmentClick", "EncoreReskinDB", "SLASH_ENCORERESKIN1", "EncoreAtlasLootDB", "SLASH_ENCOREATLASLOOT1",
}

read_globals = {
    StaticPopupDialogs = { other_fields = true, read_only = false },
    SlashCmdList = { other_fields = true, read_only = false },
    ColorPickerFrame = { other_fields = true, read_only = false },
    "Baganator", "AuctionHouseFrame", "IsLoggedIn", "PanelTemplates_DeselectTab", "PanelTemplates_SelectTab",
    "ATTACHMENTS_MAX_RECEIVE", "AcceptGroup", "AcceptQuest", "AcceptResurrect", "AcknowledgeAutoAcceptQuest",
    "Ambiguate", "Auctionator", "AuraUtil", "BANK_CONTAINER", "BossBanner", "BreakUpLargeNumbers",
    "BuyMerchantItem", "BuyTrainerService", "CANCEL", "CHAT_FRAMES", "CLASS_ICON_TCOORDS", "CUSTOM_CLASS_COLORS",
    "C_AddOns", "C_AreaPoiInfo", "C_AuctionHouse", "C_BattleNet", "C_CVar", "C_ChatInfo", "C_ClassColor",
    "C_Container", "C_FriendList", "C_GossipInfo", "C_Item", "C_LootHistory", "C_Map", "C_MerchantFrame", "C_PlayerInfo",
    "C_NamePlate", "C_PartyInfo", "C_PvP", "C_QuestLog", "C_Reputation", "C_Spell", "C_SummonInfo", "C_SuperTrack",
    "C_Texture", "C_Timer", "C_TooltipInfo", "C_TradeSkillUI", "C_Traits", "C_UIWidgetManager", "C_UnitAuras",
    "CanGuildBankRepair", "CanMerchantRepair", "CancelDuel", "ChatEdit_ActivateChat", "ChatEdit_InsertLink", "DressUpItemLink",
    "ChatEdit_UpdateHeader", "ChatFrameUtil", "ChatFrame_AddMessageEventFilter", "ChatFrame_OpenChat",
    "ChatTypeInfo", "ClearOverrideBindings", "CloseAllBags", "ClosePetition", "CompleteQuest",
    "ConfirmAcceptQuest", "ConfirmSummon", "Constants", "CopyTable", "CreateColor", "CreateDataProvider",
    "CreateFrame", "CreateScrollBoxListLinearView", "CreateSettingsButtonInitializer",
    "CreateSettingsListSectionHeaderInitializer", "DEFAULT_CHAT_FRAME", "DELETE_ITEM_CONFIRM_STRING",
    "DeclineGroup", "Dismount", "ERR_FISH_ESCAPED", "ERR_FISH_NOT_HOOKED", "ERR_INV_FULL", "ERR_ITEM_MAX_COUNT",
    "EditModeManagerFrame", "Enum", "EquipItemByName", "FACTION_ALLIANCE", "FACTION_HORDE",
    "FCF_OpenTemporaryWindow", "FauxScrollFrame_GetOffset", "FlashClientIcon", "FocusFrame",
    "GameFontDisableSmall", "GameFontNormal", "GameFontHighlight", "GameFontHighlightSmall", "GameFontNormalLarge", "GameFontNormalSmall",
    "GameTimeFrame", "GameTooltip", "GatherLite", "GeneralDockManager", "GetActiveTitle",
    "GetAreaSpiritHealerTime", "GetAuctionItemLink", "GetAuctionSellItemInfo", "GetAvailableQuestInfo",
    "GetBattlefieldArenaFaction", "GetBattlefieldPortExpiration", "GetBattlefieldScore", "GetBattlefieldStatus",
    "GetBattlefieldWinner", "GetBindingKey", "GetBindingText", "GetBuildInfo", "GetContainerItemInfo",
    "GetCreatureDifficultyColor", "GetCursorInfo", "GetCursorPosition", "GetFactionInfoByID", "GetFramerate",
    "GetGuildInfo", "GetInboxHeaderInfo", "GetInboxItem", "GetInboxNumItems", "GetInstanceInfo",
    "GetInventoryItemDurability", "GetInventoryItemID", "GetInventoryItemLink", "GetItemCount", "GetItemIcon",
    "GetLootRollItemInfo", "GetLootRollItemLink", "GetLootSlotInfo", "GetLootSlotLink", "GetMaxBattlefieldID",
    "GetMaxPlayerLevel", "GetMerchantItemID", "GetMerchantItemInfo", "GetMerchantItemLink",
    "GetMerchantItemMaxStack", "GetMerchantNumItems", "GetMinimapZoneText", "GetMoney", "GetNetStats",
    "GetNormalizedRealmName", "GetNumActiveQuests", "GetNumAvailableQuests", "GetNumBattlefieldScores",
    "GetNumGroupMembers", "GetNumLootItems", "GetNumQuestChoices", "GetNumQuestLogChoices",
    "GetNumQuestLogEntries", "GetNumQuestLogRewards", "GetNumQuestRewards", "GetNumSavedInstances",
    "GetNumSkillLines", "GetNumSubgroupMembers", "GetNumTrainerServices", "GetPhysicalScreenSize",
    "GetProfessionInfo", "GetProfessions", "GetQuestDifficultyColor", "GetQuestID", "GetQuestItemInfo",
    "GetQuestItemLink", "GetQuestLogChoiceInfo", "GetQuestLogIndexByID", "GetQuestLogItemLink",
    "GetQuestLogRewardInfo", "GetQuestLogRewardMoney", "GetQuestLogRewardXP", "GetQuestLogTitle", "GetQuestReward",
    "GetRealZoneText", "GetRealmName", "GetRepairAllCost", "GetRewardMoney", "GetRewardXP", "GetSavedInstanceInfo",
    "GetSkillLineInfo", "GetSpellCooldown", "GetSpellInfo", "GetSpellLink", "GetSubZoneText", "GetTime",
    "GetTrainerServiceCost", "GetTrainerServiceInfo", "GetWeaponEnchantInfo", "GetXPExhaustion", "GetZoneText",
    "HandleModifiedItemClick", "HasSoulstone", "HideUIPanel", "INVSLOT_MAINHAND", "INVSLOT_OFFHAND",
    "ITEM_QUALITY_COLORS", "InCombatLockdown", "InboxFrame", "InviteUnit", "IsActionInRange", "IsAltKeyDown", "IsControlKeyDown",
    "IsFishingLoot", "IsGuildMember", "IsInGroup", "IsInGuild", "IsInInstance", "IsInRaid", "IsModifiedClick",
    "IsMounted", "IsMouseButtonDown", "IsPlayerSpell", "IsQuestCompletable", "IsQuestFlaggedCompleted",
    "IsResting", "IsShiftKeyDown", "IsSpellKnown", "IsUsableAction", "Item", "ItemLocation", "ItemRefTooltip",
    "LATER", "LE_PARTY_CATEGORY_INSTANCE", "LOCALIZED_CLASS_NAMES_MALE", "LibStub", "LootSlot", "MAX_PLAYER_LEVEL",
    "MenuUtil", "MerchantFrame", "Minimap", "MinimapCluster", "MouseIsOver", "MuteSoundFile", "NO", "NUM_BAG_SLOTS",
    "NUM_BANKBAGSLOTS", "NUM_CHAT_WINDOWS", "NUM_GROUP_LOOT_FRAMES", "NumTaxiNodes", "OpenWorldMap",
    "PVPMatchScoreboard", "PixelUtil", "PlaySound", "PlayerFrame", "PowerBarColor", "Professions",
    "ProfessionsFrame", "QUESTS_DISPLAYED", "QuestGetAutoAccept", "QuestLogFrame", "QuestLogListScrollFrame",
    "QuestLogTitleButton_Resize", "QuestLog_Update", "RAID_CLASS_COLORS", "RELOADUI", "RaidNotice_AddMessage",
    "RaidWarningFrame", "RegionalUniqueNamesEnabled", "ReloadUI", "RepairAllItems", "RepopMe",
    "RequestBattlefieldScoreData", "RequestRaidInfo", "SOUNDKIT", "STANDARD_TEXT_FONT", "Screenshot",
    "ScrollBoxConstants", "ScrollUtil", "SelectActiveQuest", "SelectAvailableQuest", "SendChatMessage",
    "SetBattlefieldScoreFaction", "SetItemRef", "SetOverrideBinding", "SetOverrideBindingClick",
    "SetPortraitTextureFromCreatureDisplayID", "SetSelectedAuctionItem", "SettingsPanel", "ShowUIPanel",
    "Sound_GameSystem_GetNumOutputDrivers", "Sound_GameSystem_GetOutputDriverNameByIndex",
    "Sound_GameSystem_RestartSoundSystem", "SpellFlyout", "StaticPopup_FindVisible", "StaticPopup_Hide",
    "StaticPopup_Show", "TOOLTIP_DEFAULT_BACKGROUND_COLOR", "TOOLTIP_DEFAULT_COLOR", "TakeInboxItem",
    "TakeInboxMoney", "TargetFrame", "TaxiNodeGetType", "TaxiNodeName", "ToggleWorldMap", "TomTom",
    "TooltipDataProcessor", "UIErrorsFrame", "UIParent", "UISpecialFrames", "UiMapPoint", "UnitAffectingCombat",
    "UnitBuff", "UnitCastingInfo", "UnitChannelInfo", "UnitClass", "UnitExists", "UnitFactionGroup", "UnitGUID",
    "UnitHealth", "UnitHealthMax", "UnitInParty", "UnitInRaid", "UnitInVehicle", "UnitIsAFK", "UnitIsDead",
    "UnitIsDeadOrGhost", "UnitIsEnemy", "UnitIsGhost", "UnitIsGroupAssistant", "UnitIsGroupLeader", "UnitIsPlayer",
    "UnitLevel", "UnitName", "UnitOnTaxi", "UnitPower", "UnitPowerMax", "UnitPowerType", "UnitXP", "UnitXPMax",
    "UnmuteSoundFile", "WorldFrame", "WorldMapFrame", "WorldStateScoreFrame", "YES", "bit", "date",
    "debugprofilestop", "debugstack", "geterrorhandler", "hooksecurefunc", "issecretvalue", "issecurevariable",
    "seterrorhandler", "sortedKeys", "strsplit", "strtrim", "tContains", "time", "tinsert", "wipe",
}

-- Generated data tables: only syntax matters there.
files["EncoreEssentials_DB/Data/**"] = { ignore = { "." } }
files["EncoreEssentials_Professions/Data/**"] = { ignore = { "." } }
