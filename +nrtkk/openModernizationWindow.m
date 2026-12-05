function fig = openModernizationWindow(parentFig)
% openModernizationWindow — окно модернизации: чекбоксы из profile.modernization.
%
% parentFig — главное окно create_NRTKK_GUI (guidata с designResult, profile, h).

    if nargin < 1 || ~isgraphics(parentFig)
        error('NRTKK:ModernGui', 'Нужен handle главного окна GUI.');
    end
    st = guidata(parentFig);
    if isempty(st.designResult)
        error('NRTKK:ModernGui', 'Сначала выполните расчёт.');
    end

    prof = st.profile;
    lp = st.langPack;
    code = st.currentLang;
    mods = prof.data.modernization;
    nMod = numel(mods);

    fig = figure('Name', lcl(lp, code, 'modernTitle'), ...
        'NumberTitle', 'off', 'Position', [200 220 520 360], ...
        'Color', [0.96 0.96 0.96], 'MenuBar', 'none', 'ToolBar', 'none');

    uicontrol(fig, 'Style', 'text', 'Position', [16 318 490 22], ...
        'String', lcl(lp, code, 'modernHint'), ...
        'BackgroundColor', [0.96 0.96 0.96], 'HorizontalAlignment', 'left', ...
        'FontWeight', 'bold');

    hChecks = gobjects(nMod, 1);
    y0 = 285;
    for i = 1:nMod
        y = y0 - (i - 1) * 36;
        hChecks(i) = uicontrol(fig, 'Style', 'checkbox', ...
            'Position', [20 y 480 30], ...
            'String', sprintf('%s  (Δ %+g%%)', mods(i).title, mods(i).deltaPercent), ...
            'Value', 0, 'HorizontalAlignment', 'left', ...
            'BackgroundColor', [0.96 0.96 0.96]);
    end

    uicontrol(fig, 'Style', 'pushbutton', 'Position', [20 68 150 32], ...
        'String', lcl(lp, code, 'modernApply'), ...
        'Callback', @(~,~) onApply());
    uicontrol(fig, 'Style', 'pushbutton', 'Position', [190 68 190 32], ...
        'String', lcl(lp, code, 'modernAuto'), ...
        'Callback', @(~,~) onRecommend());
    uicontrol(fig, 'Style', 'pushbutton', 'Position', [395 68 100 32], ...
        'String', lcl(lp, code, 'modernClose'), ...
        'Callback', @(~,~) close(fig));

    function onRecommend()
        stLocal = guidata(parentFig);
        if isempty(stLocal.sys) || ~isfield(stLocal.sys, 'targets') ...
                || isempty(stLocal.sys.targets)
            warndlg(lcl(lp, code, 'errorNoCalc'), lcl(lp, code, 'modernTitle'));
            return;
        end
        try
            recIds = nrtkk.recommendModernization( ...
                stLocal.designResult, prof, stLocal.sys.targets);
            recSet = string(recIds);
            for ii = 1:nMod
                on = any(recSet == string(mods(ii).id));
                set(hChecks(ii), 'Value', double(on));
            end
        catch ME
            errordlg(ME.message, lcl(lp, code, 'errorDesign'));
        end
    end

    function onApply()
        ids = {};
        for ii = 1:nMod
            if get(hChecks(ii), 'Value') == 1
                ids{end+1} = mods(ii).id; %#ok<AGROW>
            end
        end
        if isempty(ids)
            warndlg(lcl(lp, code, 'modernNone'), lcl(lp, code, 'modernTitle'));
            return;
        end
        try
            st = guidata(parentFig);
            res = nrtkk.applyModernization(st.designResult, st.profile, ids);
            st.designResult = res;
            if ~isempty(st.sys)
                st.sys.lastResult = res;
            end
            guidata(parentFig, st);
            refreshParentUi(st);
            set(st.h.status, 'String', lcl(lp, code, 'modernApplied', numel(ids)));
        catch ME
            errordlg(ME.message, lcl(lp, code, 'errorDesign'));
        end
    end
end

function refreshParentUi(st)
    cmp = st.designResult.toComparisonTable(st.profile);
    set(st.h.uitCompare, 'Data', nrtkk.tableToUiCell(cmp), ...
        'ColumnName', nrtkk.DesignResult.comparisonTableColumnLabels());
    geo = nrtkk.StackerGeometry3D.geoFromDesignResult(st.designResult, st.profile);
    keys = {'mast_height_mm', 'fork_length_mm', 'body_length_mm', 'body_width_mm'};
    for ii = 1:min(numel(keys), numel(st.h.geoEdits))
        col = keys{ii};
        if isfield(geo, col)
            set(st.h.geoEdits(ii), 'String', num2str(geo.(col)));
        end
    end
    if isfield(st.h, 'ax3d')
        model = nrtkk.StackerGeometry3D.build(geo);
        nrtkk.StackerGeometry3D.plotModel(st.h.ax3d, model);
    end
end

function s = lcl(lp, code, key, varargin)
    s = lp.(code).(key);
    if nargin > 3
        s = sprintf(s, varargin{:});
    end
end