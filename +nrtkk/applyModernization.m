function res = applyModernization(res, profile, selectedIds)
% applyModernization — правки newMachine по выбранным мерам profile.modernization.
%
% selectedIds — cellstr/string array идентификаторов; пусто — сброс копии без правок.

    if nargin < 3 || isempty(selectedIds)
        return;
    end
    if isstring(selectedIds)
        selectedIds = cellstr(selectedIds);
    end
    selectedIds = unique(string(selectedIds));

    mods = profile.data.modernization;
    nm = res.newMachine;
    an = res.analog;

    for m = 1:numel(mods)
        mod = mods(m);
        if ~any(selectedIds == string(mod.id))
            continue;
        end
        pct = double(mod.deltaPercent);
        cols = mod.affectsColumns;
        if iscell(cols)
            cols = string(cols);
        else
            cols = string({cols});
        end
        for k = 1:numel(cols)
            col = char(cols(k));
            if ~isfield(nm, col)
                continue;
            end
            base = nm.(col);
            if ~isnumeric(base) || isnan(base)
                continue;
            end
            nm.(col) = applyDelta(col, base, pct, mod.id);
        end
    end

    imp = nrtkk.NRTKKDesignSystem.improvements(an, nm, profile);
    res = nrtkk.DesignResult(nm, an, imp, res.extrapolationMode);
end

function v = applyDelta(col, base, pct, modId)
    factor = pct / 100;
    switch col
        case 'cycle_time_s'
            if pct > 0
                v = base * max(0.5, 1 - factor);
            else
                v = base * (1 + abs(factor) * 0.05);
            end
        case 'cost_mln_rub'
            if strcmp(modId, 'lifepo4_sc')
                v = base * (1 + max(0, factor));
            else
                v = base * max(0.5, 1 - factor * 0.5);
            end
        case {'fork_length_mm', 'body_width_mm'}
            if pct == 0
                v = base * 1.06;
            else
                v = base * (1 + factor);
            end
        otherwise
            if pct >= 0
                v = base * (1 + factor);
            else
                v = base * (1 + factor);
            end
    end
end