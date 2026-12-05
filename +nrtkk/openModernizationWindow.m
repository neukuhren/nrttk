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
        'NumberTitle', 'off', 'Position', [200 180 540 420], ...
        'Color', [0.96 0.96 0.96], 'MenuBar', 'none', 'ToolBar', 'none');

    uicontrol(fig, 'Style', 'text', 'Position', [16 378 510 22], ...
        'String', lcl(lp, code, 'modernHint'), ...
        'BackgroundColor', [0.96 0.96 0.96], 'HorizontalAlignment', 'left', ...
        'FontWeight', 'bold');

    hChecks = gobjects(nMod, 1);
    y0 = 340;
    for i = 1:nMod
        y = y0 - (i - 1) * 34;
        hChecks(i) = uicontrol(fig, 'Style', 'checkbox', ...
            'Position', [20 y 500 30], ...
            'String', sprintf('%s  (Δ %+g%%)', mods(i).title, mods(i).deltaPercent), ...
            'Value', 0, 'HorizontalAlignment', 'left', ...
            'BackgroundColor', [0.96 0.96 0.96]);
    end

    uicontrol(fig, 'Style', 'text', 'Position', [16 188 510 18], ...
        'String', lcl(lp, code, 'modernComboTitle'), ...
        'BackgroundColor', [0.96 0.96 0.96], 'HorizontalAlignment', 'left', ...
        'FontWeight', 'bold', 'Tag', 'modernComboCaption');

    hRadios = gobjects(3, 1);
    for r = 1:3
        yR = 168 - (r - 1) * 28;
        hRadios(r) = uicontrol(fig, 'Style', 'radiobutton', ...
            'Position', [24 yR 492 24], ...
            'String', '', 'Value', 0, 'Visible', 'off', ...
            'BackgroundColor', [0.96 0.96 0.96], ...
            'HorizontalAlignment', 'left', ...
            'Callback', @(src,~) onPickCombo(src));
    end

    uicontrol(fig, 'Style', 'pushbutton', 'Position', [20 24 168 32], ...
        'String', lcl(lp, code, 'modernAuto'), ...
        'Callback', @(~,~) onAutoRecommend());
    uicontrol(fig, 'Style', 'pushbutton', 'Position', [200 24 120 32], ...
        'String', lcl(lp, code, 'modernApply'), ...
        'Callback', @(~,~) onApply());
    uicontrol(fig, 'Style', 'pushbutton', 'Position', [330 24 120 32], ...
        'String', lcl(lp, code, 'modernClose'), ...
        'Callback', @(~,~) close(fig));

    localSt = struct('recommendations', [], 'hRadios', hRadios, ...
        'hChecks', hChecks, 'parentFig', parentFig);
    guidata(fig, localSt);

    function onAutoRecommend()
        lst = guidata(fig);
        pst = guidata(parentFig);
        targets = readTargetsFromParent(pst);
        try
            rec = nrtkk.recommendModernization(pst.designResult, prof, targets);
        catch ME
            errordlg(ME.message, lcl(lp, code, 'errorDesign'));
            return;
        end
        if isempty(rec.combos)
            warndlg(lcl(lp, code, 'modernAutoFail'), lcl(lp, code, 'modernTitle'));
            return;
        end
        lst.recommendations = rec;
        guidata(fig, lst);
        nk = numel(rec.combos);
        for r = 1:3
            if r <= nk
                line = lcl(lp, code, 'modernComboFmt', r, rec.combos(r).score, rec.combos(r).hintRu);
                set(lst.hRadios(r), 'String', line, 'Visible', 'on', 'Value', r == 1, ...
                    'UserData', r);
            else
                set(lst.hRadios(r), 'Visible', 'off', 'Value', 0, 'UserData', []);
            end
        end
        applyComboToChecks(rec.combos(1));
        if isfield(pst, 'h') && isgraphics(pst.h.status)
            set(pst.h.status, 'String', rec.explanationRu);
        end
    end

    function onPickCombo(src)
        lst = guidata(fig);
        if isempty(lst.recommendations) || isempty(lst.recommendations.combos)
            return;
        end
        idx = get(src, 'UserData');
        if isempty(idx)
            return;
        end
        for r = 1:3
            if isgraphics(lst.hRadios(r)) && get(lst.hRadios(r), 'Visible')
                set(lst.hRadios(r), 'Value', double(get(lst.hRadios(r), 'UserData') == idx));
            end
        end
        applyComboToChecks(lst.recommendations.combos(idx));
    end

    function applyComboToChecks(combo)
        sel = string(combo.selectedIds);
        for ii = 1:nMod
            set(hChecks(ii), 'Value', double(any(sel == string(mods(ii).id))));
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
            stParent = guidata(parentFig);
            res = nrtkk.applyModernization(stParent.designResult, stParent.profile, ids);
            stParent.designResult = res;
            if ~isempty(stParent.sys)
                stParent.sys.lastResult = res;
            end
            guidata(parentFig, stParent);
            refreshParentUi(stParent);
            set(stParent.h.status, 'String', lcl(lp, code, 'modernApplied', numel(ids)));
        catch ME
            errordlg(ME.message, lcl(lp, code, 'errorDesign'));
        end
    end
end

function targets = readTargetsFromParent(st)
    if isfield(st, 'sys') && ~isempty(st.sys) && isstruct(st.sys.targets)
        targets = st.sys.targets;
        return;
    end
    if isfield(st, 'profile') && ~isempty(st.profile)
        targets = st.profile.defaultTargets();
        return;
    end
    error('NRTKK:ModernGui', 'Нет целевых требований в guidata.');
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