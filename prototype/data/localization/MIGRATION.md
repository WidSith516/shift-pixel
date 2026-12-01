# Localisation status

The localisation migration is in progress. English is a preview, not a complete translation.

## Implemented

- `prototype/data/localization/ui.csv`: Godot-compatible CSV with semantic keys and `zh_CN` / `en` columns.
- `prototype/locale_service.gd`: loads the CSV, registers Godot `Translation` instances, falls back to Chinese for missing keys, and saves the selected language with a portable-directory fallback.
- `prototype/data/ui/font_config.json`: language-specific font fallback, scale and line spacing. Both locales use `NotoSansSC-Regular.ttf`; retain `NotoSansSC-OFL.txt` when redistributing it.
- The duty desk navigation, room filter, common controls, status counts, tutorial text and selected toolbox controls have keys. Bound controls refresh when switching languages.

## Still to migrate

- Title screen, scenario names/summaries/visible objectives, narrator presets, entry loading labels, resident-creator primary controls and resident-creator observation headings now use keys; resident-generated observations, needs and stressors remain source content.
- Resident detail, conversation windows, voxel graph, facilities, access, dispatch, external areas and older modal windows. Inventory panel headings, stock rows, limits, resource preview cards and primary actions now use keys; runtime menu seed/model/save labels and report source/basis/limit labels now use keys; dynamic inventory descriptions still need migration.
- Facility work-order headings, action/result labels, work-hour text and blocking messages now use keys; recipe names, material names and dynamic reasons remain simulation content.
- Event response labels, previews, risks, cost labels and result notes in the main issue UI and non-modal issue tool now use keys; response semantics now match rule effects (handled record, relationship delta, defense delta, or aging). World-event fact labels and zone labels now use keys; event templates, generated event text, narrator runtime strings, gameplay reports and endings still need migration.
- Dynamic text currently stored in saves: migration must preserve old saves and resolve stable event/report identifiers at display time. Do not overwrite historic player input or generated text.
- Existing tool windows with unbound labels and dynamic data need explicit refresh when the locale changes.
- Add review of plural forms, CJK/Latin punctuation, right-to-left suitability if future locales require it, and long localized text at supported resolutions.
- The current English preview intentionally leaves dynamic resident names, generated dialogue, reports, events and some old modal pages in their original/source language; those are content-specific migration batches, not silently treated as translated.

## Rules for new strings

1. Use semantic domain keys, not translated text or internal filenames as identifiers.
2. Quote CSV fields containing commas and keep the same placeholders in both languages.
3. Keep raw simulation facts, player input, resident names and model-generated text as data; localize the labels and templates around them.
4. Refresh visible controls when the locale changes; do not change simulation state merely to translate it.
5. Check licensing for every redistributed font and retain its notices.

## Known environment constraints

In the current environment Godot reports failure to write `user://logs/godot.log` and failure to read the root certificate store. UI language preferences try the existing portable `shift-data` directory if `user://` is unavailable; the UI reports a save failure when neither location is writable.
