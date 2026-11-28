% CREATE_RNTTS_GUI_BILINGUAL — заглушка GUI (этап 0).
% Этап 3: подключить сценарий 1–8 и lang.ru / lang.en из profiles/stacker.json.
function create_RNTTS_GUI_bilingual()
    uialert(uifigure('Visible', 'off'), ...
        'GUI будет доступен с этапа 3. Сначала run_smoke_test.', ...
        'НРТТК', 'Icon', 'info');
end