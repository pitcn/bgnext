local T = dofile("tests/testlib.lua")
local suites = {
    "tests/test_bid_increment.lua",
    "tests/test_db_raid_labels.lua",
    "tests/test_wages_finite.lua",
    "tests/test_split_division_guards.lua",
    "tests/test_forever_specialization.lua",
    "tests/test_forever_compat_fixes.lua",
    "tests/test_rested_offline.lua",
    "tests/test_rested_sort.lua",
    "tests/test_forever_short_key_cleanup.lua",
    "tests/test_own_character_cache_identity.lua",
    "tests/test_forever_currencies.lua",
    "tests/test_forever_profession_cooldowns.lua",
    "tests/test_profession_cooldown_clock_wrap.lua",
    "tests/test_forever_activities.lua",
    "tests/test_forever_feature_entries.lua",
    "tests/test_item_api_namespace.lua",
    "tests/test_main_frame_error_reporting.lua",
    "tests/test_forever_tooltip_hooks.lua",
    "tests/test_forever_client_compat.lua",
    "tests/test_client_compat_bag_scan.lua",
    "tests/test_forever_raids.lua",
    "tests/test_forever_loot_slots.lua",
    "tests/test_forever_p1_loot.lua",
    "tests/test_loot_picker_nil_link.lua",
    "tests/test_auction_log_filter.lua",
    "tests/test_titan_weeklies.lua",
    "tests/test_wishlist_browse.lua",
    "tests/test_wishlist_browse_ui.lua",
    "tests/test_raid_welcome.lua",
    "tests/test_raid_welcome_events.lua",
    "tests/test_raid_welcome_panel.lua",
    "tests/test_ui_palette.lua",
    "tests/test_ui_toggle.lua",
    "tests/test_toggle_textures.lua",
    "tests/test_init.lua",
    "tests/test_ui_theme.lua",
    "tests/test_ui_style.lua",
    "tests/test_ui_style_appliers.lua",
    "tests/test_ui_alpha_tokens.lua",
    "tests/test_ui_tooltip_roles.lua",
    "tests/test_ux_empty_states.lua",
    "tests/test_ux_focus.lua",
    "tests/test_options_skin.lua",
    "tests/test_polestar_options.lua",
    "tests/test_polestar_sidebar.lua",
    "tests/test_polestar_popups.lua",
    "tests/test_polestar_popups2.lua",
    "tests/test_ui_surfaces_preview.lua",
    "tests/test_polestar_auction_skin.lua",
    "tests/test_polestar_equipment_filter_skin.lua",
    "tests/test_polestar_wishlist_skin.lua",
    "tests/test_polestar_leader_tools_skin.lua",
    "tests/test_polestar_robustness.lua",
    "tests/test_polestar_compat.lua",
    "tests/test_polestar_compat2.lua",
    "tests/test_polestar_era_client.lua",
    "tests/test_legacy_ledger_skin.lua",
    "tests/test_ledger_scrollbars.lua",
    "tests/test_polestar_ledger_grid.lua",
    "tests/test_polestar_ellesmere2.lua",
    "tests/test_polestar_ellesmere3.lua",
    "tests/test_polestar_ellesmere4.lua",
    "tests/test_polestar_regress_stress.lua",
    "tests/test_polestar_regress_late.lua",
    "tests/test_polestar_ellesmere5.lua",
    "tests/test_polestar_ellesmere5_ledger.lua",
    "tests/test_polestar_ellesmere6.lua",
    "tests/test_polestar_alpha_default.lua",
    "tests/test_polestar_ellesmere7.lua",
    "tests/test_polestar_alpha_true.lua",
    "tests/test_polestar_polish9.lua",
    "tests/test_ui_theme_settings.lua",
    "tests/test_english_locale.lua",
    "tests/test_identity.lua",
    "tests/test_feature_catalog.lua",
    "tests/test_feature_settings.lua",
    "tests/test_feature_management_ui.lua",
    "tests/test_guide_ui.lua",
    "tests/test_feature_runtime_gates.lua",
    "tests/test_conflict_guard.lua",
    "tests/test_data_lifecycle.lua",
    "tests/test_legacy_history_cleanup.lua",
    "tests/test_auction_price_store.lua",
    "tests/test_auction_price_catalog.lua",
    "tests/test_auction_price_codec.lua",
    "tests/test_auction_price_ui.lua",
    "tests/test_auction_price_relayout.lua",
    "tests/test_auction_price_runtime.lua",
    "tests/test_baseline_safety.lua",
    "tests/test_release_builder.lua",
    "tests/test_current_settlement.lua",
    "tests/test_current_settlement_view.lua",
    "tests/test_current_settlement_runtime.lua",
    "tests/test_current_settlement_ui.lua",
    "tests/test_current_settlement_checklist.lua",
    "tests/test_return_marker.lua",
    "tests/test_release_info.lua",
    "tests/test_update_log_layout.lua",
    "tests/test_wishlist.lua",
    "tests/test_wishlist_ui.lua",
    "tests/test_retail_loot_status.lua",
    "tests/test_wishlist_picker.lua",
    "tests/test_wishlist_reminder.lua",
    "tests/test_wishlist_priority.lua",
    "tests/test_wishlist_ui_runtime.lua",
    "tests/test_specialization_adapter.lua",
    "tests/test_equipment_filter_profiles.lua",
    "tests/test_item_primary_stats.lua",
    "tests/test_item_level.lua",
    "tests/test_equipment_filter_specializations.lua",
    "tests/test_equipment_filter_engine.lua",
    "tests/test_equipment_filter_runtime.lua",
    "tests/test_equipment_filter.lua",
    "tests/test_current_purchases.lua",
    "tests/test_equipment_filter_ui.lua",
    "tests/test_equipment_filter_all_spec_audit.lua",
    "tests/test_own_characters.lua",
    "tests/test_own_character_adapters.lua",
    "tests/test_titan_p6.lua",
    "tests/test_titan_p6_loot.lua",
    "tests/test_titan_profession_dailies.lua",
    "tests/test_titan_p6_capacity.lua",
    "tests/test_titan_p7_raids.lua",
    "tests/test_titan_overview_legendary_p6p7.lua",
    "tests/test_ulduar_footer_layout.lua",
    "tests/test_loot_item_cache.lua",
    "tests/test_ubrs_forever_item_boss.lua",
    "tests/test_auto_master_loot.lua",
    "tests/test_own_character_collector.lua",
    "tests/test_own_character_readers.lua",
    "tests/test_retail_boss_lockouts.lua",
    "tests/test_own_character_runtime.lua",
    "tests/test_own_character_view.lua",
    "tests/test_own_character_secondary_skills.lua",
    "tests/test_own_character_ui.lua",
    "tests/test_own_character_legendary_display.lua",
    "tests/test_own_character_name_column.lua",
    "tests/test_own_character_item_level_overlay.lua",
    "tests/test_role_overview_entry.lua",
    "tests/test_role_overview_scale.lua",
    "tests/test_entry_interactions.lua",
    "tests/test_entry_menu_lifecycle.lua",
    "tests/test_entry_menu_runtime.lua",
    "tests/test_player_identity.lua",
    "tests/test_trade_auction_state.lua",
    "tests/test_auction_trade_accounting.lua",
    "tests/test_bill_buyer.lua",
    "tests/test_auction_sender.lua",
    "tests/test_auction_timer_sync.lua",
    "tests/test_auction_readiness.lua",
    "tests/test_auction_pre_send_gate.lua",
    "tests/test_auction_queue.lua",
    "tests/test_auction_queue_runtime.lua",
    "tests/test_loot_auction_entry.lua",
    "tests/test_auction_start_hook.lua",
    "tests/test_direct_preset_auction.lua",
    "tests/test_ledger_capture.lua",
    "tests/test_ledger_runtime_privacy.lua",
    "tests/test_chat_yy_copy.lua",
    "tests/test_main_frame_scale.lua",
    "tests/test_tooltip_debt_cache.lua",
    "tests/test_tooltip_debt_runtime.lua",
    "tests/test_highlight_manager.lua",
    "tests/test_highlight_integration.lua",
    "tests/test_event_refresh.lua",
    "tests/test_trade_capture.lua",
    "tests/test_trade_focus.lua",
    "tests/test_current_settlement_events.lua",
    "tests/test_mail_send_attempt.lua",
    "tests/test_trade_facts.lua",
    "tests/test_auto_clear_guard.lua",
    "tests/test_auto_clear_popup.lua",
    "tests/test_bill_reset_prompt.lua",
    "tests/test_bill_reset_prompt_wiring.lua",
    "tests/test_auction_options_nil_text.lua",
    "tests/test_auction_happy_say_default.lua",
    "tests/test_auction_happy_say_migration.lua",
    "tests/test_auction_end_result.lua",
    "tests/test_auction_end_display_time_layout.lua",
    "tests/test_auto_create_bill_policy.lua",
    "tests/test_create_bill_by_auction_log.lua",
    "tests/test_role_overview_stored_cooldown_setting.lua",
    "tests/test_auction_cancel_event.lua",
    "tests/test_auction_log_sender_args.lua",
    "tests/test_trade_announcement.lua",
    "tests/test_trade_announcement_events.lua",
    "tests/test_trade_expiry_runtime.lua",
    "tests/test_leader_tools_store.lua",
    "tests/test_leader_tools_view.lua",
    "tests/test_leader_tools_runtime.lua",
    "tests/test_leader_tools_layout.lua",
    "tests/test_leader_tools_ui.lua",
    "tests/test_raid_authority.lua",
    "tests/test_raid_roster_authority.lua",
    "tests/test_auction_default_money.lua",
    "tests/test_identity_empty_realm.lua",
    "tests/test_auction_two_client_sim.lua",
    "tests/test_forever_ubrs_raid_gate.lua",
    "tests/test_full_table_sound_throttle.lua",
    "tests/test_theme_shim.lua",
}

-- Theme selection: classic (default, unchanged behaviour), preview (inject the
-- preview theme via tests/theme_shim.lua), or both (classic, then a fresh
-- process for the preview pass so globals never leak between passes).
local theme = os.getenv("BGN_TEST_THEME") or "classic"
if theme ~= "classic" and theme ~= "preview" and theme ~= "both" then
    io.stderr:write("BGN_TEST_THEME must be classic, preview or both, got " .. tostring(theme) .. "\n")
    os.exit(2)
end

local shim = dofile("tests/theme_shim.lua")
local prefix = ""
if theme == "preview" then
    shim.install("preview")
    prefix = "[preview] "
end

local pin = dofile("tests/palette_pin.lua")
for _, path in ipairs(suites) do
    if theme ~= "preview" or not shim.isExcluded(path) then
        local suite = dofile(path)
        local name = path:gsub("\\", "/"):match("([^/]+)%.lua$")
        if pin.bluePinned[name] then suite = pin.wrap("blue", suite) end
        T.run(prefix .. path, suite)
    end
end

print(string.format("%spassed=%d failed=%d", prefix, T.passed, T.failed))
local failed = T.failed > 0

if theme == "both" then
    local interpreter = (arg and arg[-1]) or "lua"
    local cmd
    if package.config:sub(1, 1) == "\\" then
        cmd = 'set "BGN_TEST_THEME=preview"&& "' .. interpreter .. '" tests/run.lua'
    else
        cmd = "BGN_TEST_THEME=preview '" .. interpreter .. "' tests/run.lua"
    end
    local r1, _, r3 = os.execute(cmd)
    -- Lua 5.1 returns the status code; 5.2+ returns true/"exit"/code.
    if not (r1 == 0 or (r1 == true and r3 == 0)) then failed = true end
end

if failed then
    os.exit(1)
end
