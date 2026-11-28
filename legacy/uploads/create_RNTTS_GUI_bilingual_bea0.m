function create_RNTTS_GUI_bilingual()
% CREATE_RNTTS_GUI_BILINGUAL - GUI подбора НРТТК с переключением языка
% (русский/английский).
% Изменения относительно исходной версии:
%   - бюджет задается в млн руб (budget_mln_rub);
%   - данные БД: stacker_database.csv (таблица 1 диссертации);
%   - исправлено формирование lang.*.categories (struct с cell).

persistent sys
if isempty(sys)
    sys = RTTCDesignSystem('stacker_database.csv');
end

% ----- Языковые ресурсы -----
persistent lang currentLang
if isempty(lang)
    lang.en = struct(...
        'title', 'RTTC Design Tool (Bilingual)', ...
        'capLabel', 'Capacity (kg)', ...
        'autLabel', 'Autonomy (h)', ...
        'budLabel', 'Budget (mln RUB)', ...
        'cycleLabel', 'Cycle time (s)', ...
        'weightsLabel', 'Weights (4 values)', ...
        'weightsHint', '(capacity, autonomy, cost, cycle time)', ...
        'btnDesign', 'Apply & Design', ...
        'btnNN', 'Run NN Predict', ...
        'btnLoadDB', 'Load DB', ...
        'btnLoadModel', 'Load NN Model', ...
        'btnSave', 'Save Table CSV', ...
        'btnPlot', 'Plot Metrics', ...
        'btnLang', 'Русский', ...
        'statusReady', 'Ready', ...
        'statusCandidates', 'Found %d candidates, displayed top %d', ...
        'statusNoCand', 'No candidates found.', ...
        'statusDbLoaded', 'Database loaded: %s', ...
        'statusModelLoaded', 'NN model loaded: %s', ...
        'statusSaved', 'Table saved to %s', ...
        'errorWeights', 'Weights must be 4 numbers.', ...
        'errorDesign', 'Error during design', ...
        'warningNoCand', 'No candidates found after filtering', ...
        'warningNoTable', 'No table to save', ...
        'infoSaved', 'Saved successfully', ...
        'nnResultTitle', 'NN result', ...
        'nnResultMsg', 'NN prediction (first 5 values): %s', ...
        'plotTitle', 'Candidate metrics comparison', ...
        'plotXlabel', 'Criteria', ...
        'plotYlabel', 'Normalized value (0=worst,1=best)', ...
        'plotLegendTarget', 'Target');
    lang.en.categories = {'Capacity','Autonomy','Cost (inv)','Cycle time'};

    lang.ru = struct(...
        'title', 'RTTC Инструмент проектирования (двуязычный)', ...
        'capLabel', 'Грузоподъёмность (кг)', ...
        'autLabel', 'Автономность (ч)', ...
        'budLabel', 'Бюджет (млн руб)', ...
        'cycleLabel', 'Время цикла (с)', ...
        'weightsLabel', 'Веса (4 значения)', ...
        'weightsHint', '(грузоподъёмность, автономность, стоимость, время цикла)', ...
        'btnDesign', 'Применить и подобрать', ...
        'btnNN', 'Запустить нейросеть', ...
        'btnLoadDB', 'Загрузить БД', ...
        'btnLoadModel', 'Загрузить модель', ...
        'btnSave', 'Сохранить таблицу CSV', ...
        'btnPlot', 'Показать график', ...
        'btnLang', 'English', ...
        'statusReady', 'Готов', ...
        'statusCandidates', 'Найдено %d кандидатов, показано %d лучших', ...
        'statusNoCand', 'Кандидаты не найдены.', ...
        'statusDbLoaded', 'База данных загружена: %s', ...
        'statusModelLoaded', 'Модель нейросети загружена: %s', ...
        'statusSaved', 'Таблица сохранена в %s', ...
        'errorWeights', 'Веса должны быть 4 числа.', ...
        'errorDesign', 'Ошибка при проектировании', ...
        'warningNoCand', 'Не найдено кандидатов после фильтрации', ...
        'warningNoTable', 'Нет таблицы для сохранения', ...
        'infoSaved', 'Сохранено успешно', ...
        'nnResultTitle', 'Результат нейросети', ...
        'nnResultMsg', 'Предсказание нейросети (первые 5 значений): %s', ...
        'plotTitle', 'Сравнение метрик кандидатов', ...
        'plotXlabel', 'Критерии', ...
        'plotYlabel', 'Нормированное значение (0=худшее, 1=лучшее)', ...
        'plotLegendTarget', 'Цель');
    lang.ru.categories = {'Грузоподъёмность','Автономность','Стоимость (обратн.)','Время цикла'};
    currentLang = 'en';
end

    % Функция для получения строки на текущем языке
    function s = lcl(key, varargin)
        s = lang.(currentLang).(key);
        if nargin > 1
            s = sprintf(s, varargin{:});
        end
    end

    % ----- Создание окна -----
    f = figure('Name', lcl('title'), 'NumberTitle','off',...
        'Position',[200 200 1100 650], 'Resize','on');

    % ----- Панель параметров -----
    hCapLabel = uicontrol('Style','text','Position',[20 590 100 20],...
        'String', lcl('capLabel'), 'FontWeight','bold');
    hCap = uicontrol('Style','edit','Position',[130 590 80 25],...
        'String',num2str(sys.projectParameters.capacity_kg));
    hAutLabel = uicontrol('Style','text','Position',[230 590 100 20],...
        'String', lcl('autLabel'), 'FontWeight','bold');
    hAut = uicontrol('Style','edit','Position',[340 590 80 25],...
        'String',num2str(sys.projectParameters.autonomy_h));
    hBudLabel = uicontrol('Style','text','Position',[440 590 80 20],...
        'String', lcl('budLabel'), 'FontWeight','bold');
    hBud = uicontrol('Style','edit','Position',[530 590 100 25],...
        'String',num2str(sys.projectParameters.budget_mln_rub));
    hCycleLabel = uicontrol('Style','text','Position',[650 590 80 20],...
        'String', lcl('cycleLabel'), 'FontWeight','bold');
    hCycle = uicontrol('Style','edit','Position',[740 590 80 25],...
        'String',num2str(sys.projectParameters.cycle_time_s));
    hWeightLabel = uicontrol('Style','text','Position',[20 550 100 20],...
        'String', lcl('weightsLabel'), 'FontWeight','bold');
    hW = uicontrol('Style','edit','Position',[130 550 300 25],...
        'String',num2str(sys.weightsVec));
    hWeightHint = uicontrol('Style','text','Position',[450 550 300 20],...
        'String', lcl('weightsHint'), 'HorizontalAlignment','left');

    % ----- Кнопки -----
    hBtnDesign = uicontrol('Style','pushbutton','Position',[20 500 120 30],...
        'String', lcl('btnDesign'), 'Callback', @onDesign);
    hBtnNN = uicontrol('Style','pushbutton','Position',[160 500 120 30],...
        'String', lcl('btnNN'), 'Callback', @onNN);
    hBtnLoadDB = uicontrol('Style','pushbutton','Position',[300 500 120 30],...
        'String', lcl('btnLoadDB'), 'Callback', @onLoadDB);
    hBtnLoadModel = uicontrol('Style','pushbutton','Position',[440 500 120 30],...
        'String', lcl('btnLoadModel'), 'Callback', @onLoadModel);
    hBtnSave = uicontrol('Style','pushbutton','Position',[580 500 120 30],...
        'String', lcl('btnSave'), 'Callback', @onSave);
    hBtnPlot = uicontrol('Style','pushbutton','Position',[720 500 120 30],...
        'String', lcl('btnPlot'), 'Callback', @onPlot);
    hBtnLang = uicontrol('Style','pushbutton','Position',[860 500 120 30],...
        'String', lcl('btnLang'), 'Callback', @onSwitchLang);

    % Текст статуса
    hStatus = uicontrol('Style','text','Position',[20 470 800 20],...
        'String', lcl('statusReady'),...
        'BackgroundColor',[0.9 0.9 0.9],'HorizontalAlignment','left');

    % Таблица результатов
    uit = uitable('Parent',f,'Position',[20 40 1060 420],...
        'Data',table2cell(sys.comparisonTable),...
        'ColumnName',sys.database.Properties.VariableNames);

    % ----- Функция обновления языка -----
    function updateLanguage()
        set(f, 'Name', lcl('title'));
        set(hCapLabel, 'String', lcl('capLabel'));
        set(hAutLabel, 'String', lcl('autLabel'));
        set(hBudLabel, 'String', lcl('budLabel'));
        set(hCycleLabel, 'String', lcl('cycleLabel'));
        set(hWeightLabel, 'String', lcl('weightsLabel'));
        set(hWeightHint, 'String', lcl('weightsHint'));
        set(hBtnDesign, 'String', lcl('btnDesign'));
        set(hBtnNN, 'String', lcl('btnNN'));
        set(hBtnLoadDB, 'String', lcl('btnLoadDB'));
        set(hBtnLoadModel, 'String', lcl('btnLoadModel'));
        set(hBtnSave, 'String', lcl('btnSave'));
        set(hBtnPlot, 'String', lcl('btnPlot'));
        set(hBtnLang, 'String', lcl('btnLang'));
        if isempty(sys.comparisonTable)
            set(hStatus, 'String', lcl('statusNoCand'));
        else
            set(hStatus, 'String', lcl('statusCandidates', ...
                height(sys.comparisonTable), min(10, height(sys.comparisonTable))));
        end
    end

    % ----- Обработчик переключения языка -----
    function onSwitchLang(~,~)
        if strcmp(currentLang, 'en')
            currentLang = 'ru';
        else
            currentLang = 'en';
        end
        updateLanguage();
    end

    % ----- Callbacks -----
    function onDesign(~,~)
        % Чтение параметров
        params.capacity_kg    = str2double(get(hCap,'String'));
        params.autonomy_h     = str2double(get(hAut,'String'));
        params.budget_mln_rub = str2double(get(hBud,'String'));
        params.cycle_time_s   = str2double(get(hCycle,'String'));
        w = str2num(get(hW,'String')); %#ok<ST2NM>
        if isempty(w) || numel(w)~=4
            errordlg(lcl('errorWeights'), lcl('errorDesign'));
            return;
        end
        sys.setProjectParameters(params);
        sys.setWeights(w);
        try
            sys.performDesign();
            t = sys.getComparisonTable();
            if isempty(t)
                warndlg(lcl('warningNoCand'), lcl('warningNoCand'));
                set(uit,'Data',cell(0,size(sys.database,2)));
                set(hStatus,'String', lcl('statusNoCand'));
            else
                set(uit,'Data',table2cell(t),'ColumnName',t.Properties.VariableNames);
                set(hStatus,'String', lcl('statusCandidates', height(t), min(10, height(t))));
            end
        catch ME
            errordlg(ME.message, lcl('errorDesign'));
            set(hStatus,'String',['Error: ' ME.message]);
        end
    end

    function onNN(~,~)
        [file,path] = uigetfile('*.csv','Select sensor data file','example_sensor_data.csv');
        if isequal(file,0)
            return;
        end
        try
            pred = sys.runNNpredict(fullfile(path,file));
            msg = sprintf(lcl('nnResultMsg'), mat2str(pred(1:min(5,end))));
            msgbox(msg, lcl('nnResultTitle'));
            set(hStatus,'String',['NN predicted on ' file]);
        catch ME
            errordlg(ME.message, lcl('nnResultTitle'));
            set(hStatus,'String',['NN error: ' ME.message]);
        end
    end

    function onLoadDB(~,~)
        [file,path] = uigetfile('*.csv','Select database CSV');
        if isequal(file,0)
            return;
        end
        try
            newSys = RTTCDesignSystem(fullfile(path,file));
            newSys.setProjectParameters(sys.projectParameters);
            newSys.setWeights(sys.weightsVec);
            sys = newSys;
            set(uit,'ColumnName',sys.database.Properties.VariableNames);
            set(hStatus,'String', lcl('statusDbLoaded', file));
            onDesign([],[]); % обновляем таблицу
        catch ME
            errordlg(ME.message, lcl('errorDesign'));
        end
    end

    function onLoadModel(~,~)
        [file,path] = uigetfile('*.mat','Select trained NN model');
        if isequal(file,0)
            return;
        end
        try
            sys.nnPredictor.load(fullfile(path,file));
            set(hStatus,'String', lcl('statusModelLoaded', file));
        catch ME
            errordlg(ME.message, lcl('errorDesign'));
        end
    end

    function onSave(~,~)
        t = sys.getComparisonTable();
        if isempty(t)
            warndlg(lcl('warningNoTable'), lcl('warningNoTable'));
            return;
        end
        [file,path] = uiputfile('comparison_result.csv','Save comparison as');
        if isequal(file,0), return; end
        writetable(t, fullfile(path,file));
        msgbox(lcl('infoSaved'), lcl('infoSaved'));
        set(hStatus,'String', lcl('statusSaved', fullfile(path,file)));
    end

    function onPlot(~,~)
        t = sys.getComparisonTable();
        if isempty(t)
            warndlg(lcl('warningNoTable'), lcl('warningNoTable'));
            return;
        end
        % Вычисление нормализованных значений
        params = sys.projectParameters;
        X  = [t.capacity_kg, t.autonomy_h, 1./(t.cost_mln_rub+1), t.cycle_time_s];
        x0 = [params.capacity_kg, params.autonomy_h, ...
              1./(params.budget_mln_rub+1), params.cycle_time_s];
        mins = min([X; x0], [], 1);
        maxs = max([X; x0], [], 1);
        denom = maxs - mins;
        denom(denom==0) = 1;
        Xn = (X - mins) ./ denom;
        x0n = (x0 - mins) ./ denom;
        nCand = size(Xn,1);
        categories = lcl('categories');
        figure('Name', lcl('plotTitle'));
        hold on;
        for i = 1:nCand
            plot(1:4, Xn(i,:), '-o', 'DisplayName', t.name{i});
        end
        plot(1:4, x0n, '--r', 'LineWidth',2, 'DisplayName', lcl('plotLegendTarget'));
        xlabel(lcl('plotXlabel'));
        ylabel(lcl('plotYlabel'));
        title(lcl('plotTitle'));
        legend('Location','best');
        grid on;
        set(gca,'XTick',1:4,'XTickLabel',categories);
        hold off;
    end

% Инициализация: обновляем язык при старте
updateLanguage();
end
