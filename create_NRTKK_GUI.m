function create_NRTKK_GUI()
% CREATE_NRTKK_GUI — GUI подбора НРТТК (этап 3).
% Сценарий: загрузка БД → профиль (опц.) → 4 требования → «Рассчитать».
% Панель 3D: геометрия из экстраполяции + ручная правка, STL (мм).

    rootDir = fileparts(mfilename('fullpath'));
    addpath(genpath(rootDir));

    profilePath = fullfile(rootDir, 'profiles', 'stacker.json');
    prof = nrtkk.MachineProfile(profilePath);
    langPack = nrtkk.NRTKKGuiResources(prof.data);
    currentLang = 'ru';

    state = struct();
    state.sys = [];
    state.dbPath = '';
    state.profilePath = profilePath;
    state.profile = prof;
    state.langPack = langPack;
    state.currentLang = currentLang;
    state.designResult = [];
    state.geometryGeo = nrtkk.StackerGeometry3D.defaultGeo();
    state.rootDir = rootDir;

    f = figure('Name', lcl(langPack, currentLang, 'appTitle'), ...
        'NumberTitle', 'off', 'Position', [120 80 1180 720], 'Resize', 'on', ...
        'CloseRequestFcn', @onClose);

    % --- Панель действий ---
    hBtnLoadDb = uicontrol(f, 'Style', 'pushbutton', 'Position', [20 670 130 28], ...
        'String', lcl(langPack, currentLang, 'loadDatabase'), ...
        'Callback', @(~,~) onLoadDb());
    hBtnLoadProf = uicontrol(f, 'Style', 'pushbutton', 'Position', [160 670 130 28], ...
        'String', lcl(langPack, currentLang, 'loadProfile'), ...
        'Callback', @(~,~) onLoadProfile());
    hBtnCalc = uicontrol(f, 'Style', 'pushbutton', 'Position', [300 670 120 28], ...
        'String', lcl(langPack, currentLang, 'calculate'), ...
        'Enable', 'off', 'Callback', @(~,~) onCalculate());
    hBtnSensors = uicontrol(f, 'Style', 'pushbutton', 'Position', [430 670 150 28], ...
        'String', lcl(langPack, currentLang, 'loadSensors'), ...
        'Enable', 'off', 'Callback', @(~,~) onLoadSensors());
    hBtnSave = uicontrol(f, 'Style', 'pushbutton', 'Position', [590 670 160 28], ...
        'String', lcl(langPack, currentLang, 'saveCandidates'), ...
        'Enable', 'off', 'Callback', @(~,~) onSaveCandidates());
    hBtnDiag = uicontrol(f, 'Style', 'pushbutton', 'Position', [760 670 130 28], ...
        'String', lcl(langPack, currentLang, 'nnDiagnostics'), ...
        'Enable', 'off', 'Callback', @(~,~) onNnDiagnostics());
    hBtnLoadModel = uicontrol(f, 'Style', 'pushbutton', 'Position', [900 670 130 28], ...
        'String', lcl(langPack, currentLang, 'loadModel'), ...
        'Visible', 'off', 'Callback', @(~,~) onLoadModel());
    hBtnLang = uicontrol(f, 'Style', 'pushbutton', 'Position', [1040 670 120 28], ...
        'String', lcl(langPack, currentLang, 'btnLang'), ...
        'Callback', @(~,~) onSwitchLang());

    hStatus = uicontrol(f, 'Style', 'text', 'Position', [20 638 1140 22], ...
        'String', lcl(langPack, currentLang, 'statusNoDb'), ...
        'BackgroundColor', [0.92 0.92 0.92], 'HorizontalAlignment', 'left');

  % --- Требования (4 поля из профиля) ---
    uicontrol(f, 'Style', 'text', 'Position', [20 610 250 18], ...
        'String', lcl(langPack, currentLang, 'panelTargets'), 'FontWeight', 'bold');
    targets = prof.defaultTargets();
    tf = prof.data.targetFields;
    hTargetEdits = gobjects(numel(tf), 1);
    hTargetLabels = gobjects(numel(tf), 1);
    x0 = 20;
    for k = 1:numel(tf)
        lbl = sprintf('%s (%s)', tf(k).labelRu, tf(k).unitRu);
        hTargetLabels(k) = uicontrol(f, 'Style', 'text', 'Position', [x0 585 200 18], ...
            'String', lbl, 'HorizontalAlignment', 'left');
        col = tf(k).column;
        hTargetEdits(k) = uicontrol(f, 'Style', 'edit', 'Position', [x0 560 90 24], ...
            'String', num2str(targets.(col)));
        x0 = x0 + 210;
    end

    % --- Кандидаты ---
    uicontrol(f, 'Style', 'text', 'Position', [20 530 200 18], ...
        'String', lcl(langPack, currentLang, 'panelCandidates'), 'FontWeight', 'bold');
    uitCand = uitable(f, 'Position', [20 280 720 245], 'Data', cell(0, 1));

    % --- Итог: аналог / новое ТС ---
    uicontrol(f, 'Style', 'text', 'Position', [760 530 300 18], ...
        'String', lcl(langPack, currentLang, 'panelCompare'), 'FontWeight', 'bold');
    hAnalogCap = uicontrol(f, 'Style', 'text', 'Position', [760 505 380 18], ...
        'String', '—', 'HorizontalAlignment', 'left');
    hNewCap = uicontrol(f, 'Style', 'text', 'Position', [760 485 380 18], ...
        'String', '—', 'HorizontalAlignment', 'left');
    uitCompare = uitable(f, 'Position', [760 280 400 200], 'Data', cell(0, 1));
    hBtnPlotCand = uicontrol(f, 'Style', 'pushbutton', 'Position', [760 248 125 24], ...
        'String', lcl(langPack, currentLang, 'plotCandidates'), ...
        'Enable', 'off', 'Callback', @(~,~) onPlotCandidates());
    hBtnPlotCmp = uicontrol(f, 'Style', 'pushbutton', 'Position', [895 248 125 24], ...
        'String', lcl(langPack, currentLang, 'plotCompare'), ...
        'Enable', 'off', 'Callback', @(~,~) onPlotCompare());
    hBtnModern = uicontrol(f, 'Style', 'pushbutton', 'Position', [1030 248 130 24], ...
        'String', lcl(langPack, currentLang, 'openModernization'), ...
        'Enable', 'off', 'Callback', @(~,~) onModernization());

    % --- 3D: axes + поля геометрии + STL ---
    p3d = uipanel(f, 'Title', lcl(langPack, currentLang, 'panel3d'), ...
        'Position', [0.64 0.04 0.34 0.28]);
    hAx3d = axes('Parent', p3d, 'Units', 'normalized', ...
        'Position', [0.07 0.40 0.90 0.56]);
    rotate3d(hAx3d, 'on');
    hHint3d = uicontrol(p3d, 'Style', 'text', 'Units', 'normalized', ...
        'Position', [0.07 0.93 0.90 0.06], ...
        'String', lcl(langPack, currentLang, 'hint3d'), ...
        'HorizontalAlignment', 'center', 'FontSize', 8);

    geoKeys = {'mast_height_mm', 'fork_length_mm', 'body_length_mm', 'body_width_mm'};
    geoLangKeys = {'geoMast', 'geoFork', 'geoBodyL', 'geoBodyW'};
    hGeoLabels = gobjects(numel(geoKeys), 1);
    hGeoEdits = gobjects(numel(geoKeys), 1);
    yTop = 0.34;
    for kg = 1:numel(geoKeys)
        yRow = yTop - (kg - 1) * 0.09;
        hGeoLabels(kg) = uicontrol(p3d, 'Style', 'text', 'Units', 'normalized', ...
            'Position', [0.07 yRow 0.55 0.07], ...
            'String', lcl(langPack, currentLang, geoLangKeys{kg}), ...
            'HorizontalAlignment', 'left', 'FontSize', 8);
        col = geoKeys{kg};
        hGeoEdits(kg) = uicontrol(p3d, 'Style', 'edit', 'Units', 'normalized', ...
            'Position', [0.64 yRow 0.33 0.07], ...
            'String', num2str(state.geometryGeo.(col)));
    end
    hBtnRebuild3d = uicontrol(p3d, 'Style', 'pushbutton', 'Units', 'normalized', ...
        'Position', [0.07 0.05 0.42 0.10], ...
        'String', lcl(langPack, currentLang, 'btnRebuild3d'), ...
        'Callback', @(~,~) onRebuild3d());
    hBtnExportStl = uicontrol(p3d, 'Style', 'pushbutton', 'Units', 'normalized', ...
        'Position', [0.55 0.05 0.42 0.10], ...
        'String', lcl(langPack, currentLang, 'btnExportStl'), ...
        'Callback', @(~,~) onExportStl());

    state.h = struct( ...
        'f', f, ...
        'loadDb', hBtnLoadDb, ...
        'loadProf', hBtnLoadProf, ...
        'calc', hBtnCalc, ...
        'sensors', hBtnSensors, ...
        'save', hBtnSave, ...
        'diag', hBtnDiag, ...
        'loadModel', hBtnLoadModel, ...
        'lang', hBtnLang, ...
        'status', hStatus, ...
        'targetEdits', hTargetEdits, ...
        'targetLabels', hTargetLabels, ...
        'uitCand', uitCand, ...
        'uitCompare', uitCompare, ...
        'analogCap', hAnalogCap, ...
        'newCap', hNewCap, ...
        'panel3d', p3d, ...
        'ax3d', hAx3d, ...
        'hint3d', hHint3d, ...
        'geoLabels', hGeoLabels, ...
        'geoEdits', hGeoEdits, ...
        'rebuild3d', hBtnRebuild3d, ...
        'exportStl', hBtnExportStl, ...
        'plotCand', hBtnPlotCand, ...
        'plotCmp', hBtnPlotCmp, ...
        'modern', hBtnModern);

    guidata(f, state);
    rebuild3dModel(false);
    updateModeUi();

    % ===== Callbacks =====
    function s = lcl(lp, code, key, varargin)
        s = lp.(code).(key);
        if nargin > 3
            s = sprintf(s, varargin{:});
        end
    end

    function st = getState()
        st = guidata(f);
    end

    function setState(st)
        guidata(f, st);
    end

    function updateModeUi()
        st = getState();
        if isempty(st.sys)
            set(st.h.loadModel, 'Visible', 'off');
            set(st.h.diag, 'Enable', 'off');
            return;
        end
        if strcmp(st.sys.extrapolationModeActive, 'nn') && st.sys.nnPredictor.isLoaded
            set(st.h.loadModel, 'Visible', 'off');
            set(st.h.diag, 'Enable', 'on');
        else
            set(st.h.loadModel, 'Visible', 'on');
            set(st.h.diag, 'Enable', 'off');
        end
    end

    function refreshLanguage()
        st = getState();
        lp = st.langPack;
        code = st.currentLang;
        set(st.h.f, 'Name', lcl(lp, code, 'appTitle'));
        set(st.h.loadDb, 'String', lcl(lp, code, 'loadDatabase'));
        set(st.h.loadProf, 'String', lcl(lp, code, 'loadProfile'));
        set(st.h.calc, 'String', lcl(lp, code, 'calculate'));
        set(st.h.sensors, 'String', lcl(lp, code, 'loadSensors'));
        set(st.h.save, 'String', lcl(lp, code, 'saveCandidates'));
        set(st.h.diag, 'String', lcl(lp, code, 'nnDiagnostics'));
        set(st.h.loadModel, 'String', lcl(lp, code, 'loadModel'));
        set(st.h.lang, 'String', lcl(lp, code, 'btnLang'));
        set(st.h.panel3d, 'Title', lcl(lp, code, 'panel3d'));
        set(st.h.hint3d, 'String', lcl(lp, code, 'hint3d'));
        set(st.h.rebuild3d, 'String', lcl(lp, code, 'btnRebuild3d'));
        set(st.h.exportStl, 'String', lcl(lp, code, 'btnExportStl'));
        set(st.h.plotCand, 'String', lcl(lp, code, 'plotCandidates'));
        set(st.h.plotCmp, 'String', lcl(lp, code, 'plotCompare'));
        set(st.h.modern, 'String', lcl(lp, code, 'openModernization'));
        geoLangKeysLocal = {'geoMast', 'geoFork', 'geoBodyL', 'geoBodyW'};
        for ii = 1:min(numel(geoLangKeysLocal), numel(st.h.geoLabels))
            set(st.h.geoLabels(ii), 'String', lcl(lp, code, geoLangKeysLocal{ii}));
        end
    end

    function onSwitchLang(~, ~)
        st = getState();
        if strcmp(st.currentLang, 'ru')
            st.currentLang = 'en';
        else
            st.currentLang = 'ru';
        end
        setState(st);
        refreshLanguage();
    end

    function targetsIn = readTargetsFromEdits()
        st = getState();
        tfLocal = st.profile.data.targetFields;
        vals = struct();
        for ii = 1:numel(tfLocal)
            col = tfLocal(ii).column;
            raw = get(st.h.targetEdits(ii), 'String');
            vals.(col) = str2double(raw);
        end
        targetsIn = nrtkk.parseGuiTargets(st.profile, vals);
    end

    function onLoadDb(~, ~)
        st = getState();
        [file, path] = uigetfile('*.csv', ...
            lcl(st.langPack, st.currentLang, 'dlgDbFilter'));
        if isequal(file, 0)
            return;
        end
        dbFile = fullfile(path, file);
        try
            st.sys = nrtkk.NRTKKDesignSystem(dbFile, st.profilePath);
            st.dbPath = dbFile;
            st.designResult = [];
            setState(st);
            modeStr = st.sys.extrapolationModeActive;
            if strcmp(modeStr, 'nn')
                modeLbl = lcl(st.langPack, st.currentLang, 'modeNn');
            else
                modeLbl = lcl(st.langPack, st.currentLang, 'modeLinear');
            end
            nRows = height(st.sys.database);
            set(st.h.status, 'String', lcl(st.langPack, st.currentLang, ...
                'statusDbLoaded', file, nRows, modeLbl));
            set(st.h.calc, 'Enable', 'on');
            set(st.h.sensors, 'Enable', 'off');
            set(st.h.save, 'Enable', 'off');
            set(st.h.uitCand, 'Data', cell(0, 1), 'ColumnName', {});
            set(st.h.uitCompare, 'Data', cell(0, 1), 'ColumnName', {});
            set(st.h.analogCap, 'String', '—');
            set(st.h.newCap, 'String', '—');
            setPlotButtonsEnabled(false);
            updateModeUi();
        catch ME
            errordlg(ME.message, lcl(st.langPack, st.currentLang, 'errorDesign'));
        end
    end

    function onLoadProfile(~, ~)
        st = getState();
        [file, path] = uigetfile('*.json', ...
            lcl(st.langPack, st.currentLang, 'dlgProfileFilter'));
        if isequal(file, 0)
            return;
        end
        try
            newPath = fullfile(path, file);
            st.profilePath = newPath;
            st.profile = nrtkk.MachineProfile(newPath);
            st.langPack = nrtkk.NRTKKGuiResources(st.profile.data);
            targ = st.profile.defaultTargets();
            tfLocal = st.profile.data.targetFields;
            for ii = 1:min(numel(tfLocal), numel(st.h.targetEdits))
                col = tfLocal(ii).column;
                set(st.h.targetEdits(ii), 'String', num2str(targ.(col)));
                set(st.h.targetLabels(ii), 'String', ...
                    sprintf('%s (%s)', tfLocal(ii).labelRu, tfLocal(ii).unitRu));
            end
            if ~isempty(st.dbPath)
                st.sys = nrtkk.NRTKKDesignSystem(st.dbPath, st.profilePath);
            end
            setState(st);
            refreshLanguage();
            profMsg = sprintf(lcl(st.langPack, st.currentLang, 'statusProfileLoaded'), file);
            set(st.h.status, 'String', profMsg);
            updateModeUi();
        catch ME
            errordlg(ME.message, lcl(st.langPack, st.currentLang, 'errorDesign'));
        end
    end

    function onCalculate(~, ~)
        st = getState();
        if isempty(st.sys)
            errordlg(lcl(st.langPack, st.currentLang, 'errorNoDb'), ...
                lcl(st.langPack, st.currentLang, 'errorDesign'));
            return;
        end
        try
            targetsIn = readTargetsFromEdits();
        catch
            errordlg(lcl(st.langPack, st.currentLang, 'errorTargets'), ...
                lcl(st.langPack, st.currentLang, 'errorDesign'));
            return;
        end
        try
            [cand, res, modeStr] = nrtkk.guiExecuteDesign(st.sys, targetsIn);
            st.designResult = res;
            setState(st);

            candCols = nrtkk.databaseColumnLabelsRu(st.profile, cand.Properties.VariableNames);
            set(st.h.uitCand, 'Data', nrtkk.tableToUiCell(cand), ...
                'ColumnName', candCols);
            cmp = res.toComparisonTable(st.profile);
            set(st.h.uitCompare, 'Data', nrtkk.tableToUiCell(cmp), ...
                'ColumnName', nrtkk.DesignResult.comparisonTableColumnLabels());

            aName = string(res.analog.name);
            nName = string(res.newMachine.name);
            if ismissing(aName) || strlength(aName) == 0
                aName = "—";
            end
            if ismissing(nName) || strlength(nName) == 0
                nName = "НРТТК";
            end
            set(st.h.analogCap, 'String', ...
                lcl(st.langPack, st.currentLang, 'analogCaption', char(aName)));
            set(st.h.newCap, 'String', ...
                lcl(st.langPack, st.currentLang, 'newMachineCaption', char(nName)));

            if strcmp(modeStr, 'nn')
                modeLbl = lcl(st.langPack, st.currentLang, 'modeNn');
            else
                modeLbl = lcl(st.langPack, st.currentLang, 'modeLinear');
            end
            set(st.h.status, 'String', lcl(st.langPack, st.currentLang, ...
                'statusCalculated', char(aName), modeLbl));
            set(st.h.sensors, 'Enable', 'on');
            set(st.h.save, 'Enable', 'on');
            applyGeometryFromDesignResult(res);
            setPlotButtonsEnabled(true);
            updateModeUi();
        catch ME
            errordlg(ME.message, lcl(st.langPack, st.currentLang, 'errorDesign'));
            set(st.h.status, 'String', ME.message);
        end
    end

    function setPlotButtonsEnabled(on)
        st = getState();
        if on
            en = 'on';
        else
            en = 'off';
        end
        set(st.h.plotCand, 'Enable', en);
        set(st.h.plotCmp, 'Enable', en);
        set(st.h.modern, 'Enable', en);
    end

    function onPlotCandidates(~, ~)
        st = getState();
        if isempty(st.sys) || isempty(st.designResult)
            warndlg(lcl(st.langPack, st.currentLang, 'warningNoPlot'), ...
                lcl(st.langPack, st.currentLang, 'plotCandidates'));
            return;
        end
        try
            cand = st.sys.getCandidates();
            if isempty(cand)
                warndlg(lcl(st.langPack, st.currentLang, 'warningNoCand'), ...
                    lcl(st.langPack, st.currentLang, 'plotCandidates'));
                return;
            end
            targetsIn = readTargetsFromEdits();
            nrtkk.plotCandidateMetrics(cand, targetsIn, st.profile);
        catch ME
            errordlg(ME.message, lcl(st.langPack, st.currentLang, 'errorDesign'));
        end
    end

    function onPlotCompare(~, ~)
        st = getState();
        if isempty(st.designResult)
            warndlg(lcl(st.langPack, st.currentLang, 'warningNoPlot'), ...
                lcl(st.langPack, st.currentLang, 'plotCompare'));
            return;
        end
        try
            nrtkk.plotNewVsAnalog(st.designResult, st.profile);
        catch ME
            errordlg(ME.message, lcl(st.langPack, st.currentLang, 'errorDesign'));
        end
    end

    function onModernization(~, ~)
        st = getState();
        if isempty(st.designResult)
            warndlg(lcl(st.langPack, st.currentLang, 'errorNoCalc'), ...
                lcl(st.langPack, st.currentLang, 'modernTitle'));
            return;
        end
        try
            nrtkk.openModernizationWindow(f);
        catch ME
            errordlg(ME.message, lcl(st.langPack, st.currentLang, 'errorDesign'));
        end
    end

    function onLoadSensors(~, ~)
        st = getState();
        if isempty(st.designResult)
            warndlg(lcl(st.langPack, st.currentLang, 'errorNoCalc'), ...
                lcl(st.langPack, st.currentLang, 'errorDesign'));
            return;
        end
        [file, path] = uigetfile('*.csv', ...
            lcl(st.langPack, st.currentLang, 'dlgSensorFilter'));
        if isequal(file, 0)
            return;
        end
        try
            res = nrtkk.applySensorCorrections(st.designResult, fullfile(path, file));
            st.designResult = res;
            st.sys.lastResult = res;
            setState(st);
            cmp = res.toComparisonTable(st.profile);
            set(st.h.uitCompare, 'Data', nrtkk.tableToUiCell(cmp), ...
                'ColumnName', nrtkk.DesignResult.comparisonTableColumnLabels());
            set(st.h.status, 'String', lcl(st.langPack, st.currentLang, ...
                'statusSensors', file));
            applyGeometryFromDesignResult(res);
        catch ME
            errordlg(ME.message, lcl(st.langPack, st.currentLang, 'errorDesign'));
        end
    end

    function onSaveCandidates(~, ~)
        st = getState();
        if isempty(st.sys) || isempty(st.sys.getCandidates())
            warndlg(lcl(st.langPack, st.currentLang, 'warningNoTable'), ...
                lcl(st.langPack, st.currentLang, 'warningNoTable'));
            return;
        end
        [file, path] = uiputfile('*.csv', ...
            lcl(st.langPack, st.currentLang, 'dlgSaveFilter'), 'candidates.csv');
        if isequal(file, 0)
            return;
        end
        outPath = fullfile(path, file);
        writetable(st.sys.getCandidates(), outPath);
        msgbox(lcl(st.langPack, st.currentLang, 'infoSaved'), ...
            lcl(st.langPack, st.currentLang, 'infoSaved'));
        set(st.h.status, 'String', lcl(st.langPack, st.currentLang, ...
            'statusSaved', outPath));
    end

    function onNnDiagnostics(~, ~)
        st = getState();
        if isempty(st.sys) || ~strcmp(st.sys.extrapolationModeActive, 'nn') ...
                || ~st.sys.nnPredictor.isLoaded
            warndlg(lcl(st.langPack, st.currentLang, 'warningNoNn'), ...
                lcl(st.langPack, st.currentLang, 'nnDiagnostics'));
            return;
        end
        try
            diagTitle = st.profile.data.plotLabels.nnDiagnosticsTitleRu;
            oldFigs = findall(0, 'Type', 'figure', 'Name', diagTitle);
            if ~isempty(oldFigs)
                close(oldFigs);
            end
            nrtkk.plotNNDiagnostics(st.sys.nnDiagnostics, st.profile);
        catch ME
            errordlg(ME.message, lcl(st.langPack, st.currentLang, 'errorDesign'));
        end
    end

    function onLoadModel(~, ~)
        st = getState();
        if isempty(st.sys)
            errordlg(lcl(st.langPack, st.currentLang, 'errorNoDb'), ...
                lcl(st.langPack, st.currentLang, 'errorDesign'));
            return;
        end
        [file, path] = uigetfile('*.mat', ...
            lcl(st.langPack, st.currentLang, 'dlgModelFilter'));
        if isequal(file, 0)
            return;
        end
        try
            st.sys.nnPredictor.load(fullfile(path, file));
            st.sys.extrapolationModeActive = 'nn';
            setState(st);
            set(st.h.status, 'String', lcl(st.langPack, st.currentLang, ...
                'statusModelLoaded', file));
            set(st.h.loadModel, 'Visible', 'off');
            set(st.h.diag, 'Enable', 'on');
        catch ME
            errordlg(ME.message, lcl(st.langPack, st.currentLang, 'errorDesign'));
        end
    end

    function applyGeometryFromDesignResult(res)
        st = getState();
        st.geometryGeo = nrtkk.StackerGeometry3D.geoFromDesignResult(res, st.profile);
        setState(st);
        syncGeoEditsFromStruct(st.geometryGeo);
        rebuild3dModel(false);
    end

    function syncGeoEditsFromStruct(geo)
        st = getState();
        keys = {'mast_height_mm', 'fork_length_mm', 'body_length_mm', 'body_width_mm'};
        for ii = 1:min(numel(keys), numel(st.h.geoEdits))
            set(st.h.geoEdits(ii), 'String', num2str(geo.(keys{ii})));
        end
    end

    function geo = readGeoFromEdits()
        st = getState();
        keys = {'mast_height_mm', 'fork_length_mm', 'body_length_mm', 'body_width_mm'};
        vals = struct();
        for ii = 1:numel(keys)
            raw = get(st.h.geoEdits(ii), 'String');
            v = str2double(raw);
            if isnan(v)
                error('NRTKK:GeoEdit', 'Некорректное значение: %s', keys{ii});
            end
            vals.(keys{ii}) = v;
        end
        geo = nrtkk.StackerGeometry3D.readGeoFromStruct(vals);
        st.geometryGeo = geo;
        setState(st);
    end

    function rebuild3dModel(updateStatus)
        if nargin < 1
            updateStatus = true;
        end
        st = getState();
        try
            geo = readGeoFromEdits();
        catch
            geo = st.geometryGeo;
        end
        model = nrtkk.StackerGeometry3D.build(geo);
        nrtkk.StackerGeometry3D.plotModel(st.h.ax3d, model);
        if updateStatus
            set(st.h.status, 'String', lcl(st.langPack, st.currentLang, 'status3dRebuilt'));
        end
    end

    function onRebuild3d(~, ~)
        try
            rebuild3dModel(true);
        catch ME
            st = getState();
            errordlg(ME.message, lcl(st.langPack, st.currentLang, 'errorDesign'));
        end
    end

    function onExportStl(~, ~)
        st = getState();
        try
            geo = readGeoFromEdits();
        catch ME
            errordlg(ME.message, lcl(st.langPack, st.currentLang, 'errorDesign'));
            return;
        end
        [file, path] = uiputfile('*.stl', ...
            lcl(st.langPack, st.currentLang, 'dlgStlFilter'), 'nrttk_stacker.stl');
        if isequal(file, 0)
            return;
        end
        outPath = fullfile(path, file);
        try
            nrtkk.exportStlFromGeometry(outPath, geo);
            rebuild3dModel(false);
            set(st.h.status, 'String', lcl(st.langPack, st.currentLang, ...
                'statusStlSaved', outPath));
        catch ME
            errordlg(ME.message, lcl(st.langPack, st.currentLang, 'errorDesign'));
        end
    end

    function onClose(~, ~)
        delete(f);
    end
end