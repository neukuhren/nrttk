function rec = recommendModernization(designResult, profile, targets, opts)
% recommendModernization — перебор подмножеств profile.modernization, ранжирование к целям GUI.
%
% rec.combos(k): .selectedIds, .score, .scoreBefore, .hintRu
% rec.explanationRu — сводка для статусной строки
% opts.topK (default 3), opts.requireFilterPass (default true)

    if nargin < 4 || isempty(opts)
        opts = struct();
    end
    if ~isfield(opts, 'topK') || isempty(opts.topK)
        opts.topK = 3;
    end
    if ~isfield(opts, 'requireFilterPass') || isempty(opts.requireFilterPass)
        opts.requireFilterPass = true;
    end

    mods = profile.data.modernization;
    nMod = numel(mods);
    modIds = arrayfun(@(m) char(m.id), mods, 'UniformOutput', false);

    nm0 = designResult.newMachine;
    tbl0 = structToTable(nm0);
    d0 = nrtkk.NRTKKDesignSystem.rankingDistances(tbl0, targets, profile);
    scoreBefore = d0(1);

    combos = struct('selectedIds', {}, 'score', {}, 'scoreBefore', {}, 'hintRu', {});
    nSubset = 2^nMod - 1;
    for mask = 1:nSubset
        ids = {};
        for j = 1:nMod
            if bitget(mask, j)
                ids{end+1} = modIds{j}; %#ok<AGROW>
            end
        end
        resTry = nrtkk.applyModernization(designResult, profile, ids);
        if opts.requireFilterPass && ...
                ~passesFilterRules(resTry.newMachine, targets, profile)
            continue;
        end
        tbl = structToTable(resTry.newMachine);
        sc = nrtkk.NRTKKDesignSystem.rankingDistances(tbl, targets, profile);
        hint = buildHintRu(nm0, resTry.newMachine, targets, profile);
        entry = struct();
        entry.selectedIds = ids;
        entry.score = sc(1);
        entry.scoreBefore = scoreBefore;
        entry.hintRu = hint;
        combos(end + 1) = entry; %#ok<AGROW>
    end

    if isempty(combos)
        rec = struct();
        rec.combos = struct('selectedIds', {}, 'score', {}, 'scoreBefore', {}, 'hintRu', {});
        rec.scoreBefore = scoreBefore;
        rec.explanationRu = 'Нет сочетаний мер, удовлетворяющих фильтрам профиля.';
        return;
    end

    scores = [combos.score];
    [~, ord] = sort(scores, 'ascend');
    k = min(opts.topK, numel(ord));
    rec = struct();
    rec.combos = combos(ord(1:k));
    rec.scoreBefore = scoreBefore;
    rec.explanationRu = sprintf( ...
        'Перебрано %d из %d сочетаний; лучший score %.3f (до модернизации %.3f).', ...
        numel(combos), nSubset, rec.combos(1).score, scoreBefore);
end

function pass = passesFilterRules(nm, targets, profile)
    pass = true;
    rules = profile.data.filterRules;
    for i = 1:numel(rules)
        rule = rules(i);
        col = rule.column;
        tField = rule.targetField;
        if ~isfield(nm, col)
            pass = false;
            return;
        end
        colVal = nrtkk.NRTKKDesignSystem.toNumeric(nm.(col));
        if numel(colVal) > 1
            colVal = colVal(1);
        end
        tVal = targets.(tField);
        switch rule.op
            case ">="
                if strcmp(col, 'capacity_kg')
                    ok = isnan(colVal) || (colVal >= tVal);
                else
                    ok = colVal >= tVal;
                end
            case "<="
                ok = isnan(colVal) || (colVal <= tVal);
            otherwise
                ok = true;
        end
        if ~ok
            pass = false;
            return;
        end
    end
end

function tbl = structToTable(nm)
    if isempty(nm)
        tbl = table();
        return;
    end
    tbl = struct2table(nm, 'AsArray', true);
    if height(tbl) > 1
        tbl = tbl(1, :);
    end
end

function hint = buildHintRu(nmBefore, nmAfter, targets, profile)
    rf = profile.data.rankingFields;
    n = numel(rf);
    gain = zeros(n, 1);
    labels = strings(n, 1);
    for i = 1:n
        col = rf(i).column;
        w = double(nrtkk.NRTKKDesignSystem.scalarFirst(rf(i).weight));
        dB = fieldDistance(nmBefore, col, rf(i), targets);
        dA = fieldDistance(nmAfter, col, rf(i), targets);
        gain(i) = w * (dB - dA);
        labels(i) = labelForColumn(col, profile);
    end
    [gSorted, ord] = sort(gain, 'descend');
    parts = strings(0, 1);
    for k = 1:min(3, n)
        if gSorted(k) <= 1e-6
            break;
        end
        parts(end + 1, 1) = labels(ord(k)); %#ok<AGROW>
    end
    if isempty(parts)
        hint = 'Ближе к целевым метрикам (суммарный score).';
        return;
    end
    hint = ['Сильнее подтянулись: ', strjoin(parts, ', ')];
end

function d = fieldDistance(nm, col, rfEntry, targets)
    if ~isfield(nm, col)
        d = 0;
        return;
    end
    cval = double(nm.(col));
    if isnan(cval)
        d = 0;
        return;
    end
    if isfield(rfEntry, 'inverseCost') && nrtkk.NRTKKDesignSystem.flagTrue(rfEntry.inverseCost)
        cval = 1 / (cval + 1);
        tval = 1 / (targets.budget_mln_rub + 1);
    elseif isfield(rfEntry, 'inverse') && nrtkk.NRTKKDesignSystem.flagTrue(rfEntry.inverse)
        tname = col;
        if strcmp(col, 'cost_mln_rub')
            tname = 'budget_mln_rub';
        end
        if isfield(targets, tname)
            tval = targets.(tname);
        else
            tval = cval;
        end
    else
        tname = col;
        if strcmp(col, 'cost_mln_rub')
            tname = 'budget_mln_rub';
        end
        if isfield(targets, tname)
            tval = targets.(tname);
        else
            tval = cval;
        end
    end
    mins = min(cval, tval);
    maxs = max(cval, tval);
    denom = maxs - mins;
    if denom == 0
        denom = 1;
    end
    cn = (cval - mins) ./ denom;
    t0 = (tval - mins) ./ denom;
    d = abs(cn - t0);
end

function lbl = labelForColumn(col, profile)
    tf = profile.data.targetFields;
    for i = 1:numel(tf)
        if strcmp(tf(i).column, col) || (strcmp(col, 'cost_mln_rub') && strcmp(tf(i).column, 'budget_mln_rub'))
            lbl = string(tf(i).labelRu);
            return;
        end
    end
    cm = profile.data.compareMetrics;
    for i = 1:numel(cm)
        if strcmp(cm(i).column, col)
            lbl = string(cm(i).labelRu);
            return;
        end
    end
    lbl = string(col);
end