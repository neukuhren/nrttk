classdef LinearExtrapolator
    % LinearExtrapolator — линейная экстраполяция при n < nnMinRows.

    methods (Static)
        function newRow = extrapolate(analog, targets, profile, database)
            % Взвешенная интерполяция числовых полей и масштаб геометрии.
            arguments
                analog (1,1) struct
                targets (1,1) struct
                profile (1,1) nrtkk.MachineProfile
                database table
            end

            newRow = analog;
            capA = nrtkk.LinearExtrapolator.getField(analog, 'capacity_kg');
            capT = targets.capacity_kg;
            if isnan(capA) || capA <= 0
                capA = median(nrtkk.LinearExtrapolator.columnNumeric(database, 'capacity_kg'));
            end
            ratio = capT / capA;

            linCols = string({profile.data.extrapolation.linearNumericColumns{:}});
            for k = 1:numel(linCols)
                col = linCols(k);
                if ismember(col, ["capacity_kg", "autonomy_h", "cycle_time_s", "cost_mln_rub"])
                    continue;
                end
                vA = nrtkk.LinearExtrapolator.getField(analog, col);
                if isnan(vA)
                    vA = median(nrtkk.LinearExtrapolator.columnNumeric(database, col));
                end
                scale = nrtkk.LinearExtrapolator.columnScale(col, ratio);
                newRow.(col) = vA * scale;
            end

            % Жёсткие целевые требования
            newRow.capacity_kg = capT;
            if isfield(targets, 'autonomy_h')
                newRow.autonomy_h = targets.autonomy_h;
            end
            if isfield(targets, 'cycle_time_s')
                newRow.cycle_time_s = targets.cycle_time_s;
            end
            if isfield(targets, 'budget_mln_rub')
                newRow.cost_mln_rub = min( ...
                    nrtkk.LinearExtrapolator.getField(analog, 'cost_mln_rub'), ...
                    targets.budget_mln_rub);
            end

            geo = string({profile.data.extrapolation.geometryColumns{:}});
            for g = 1:numel(geo)
                col = geo(g);
                vA = nrtkk.LinearExtrapolator.getField(analog, col);
                if isnan(vA)
                    vA = median(nrtkk.LinearExtrapolator.columnNumeric(database, col));
                end
                newRow.(col) = vA * ratio;
            end

            if isfield(analog, 'name')
                newRow.name = sprintf('НРТТК-%s', string(analog.name));
            else
                newRow.name = 'НРТТК-новое';
            end
            if isfield(analog, 'source')
                newRow.source = 'экстраполяция (линейный режим)';
            end
        end

        function v = getField(s, name)
            if isfield(s, name)
                v = double(s.(name));
                if isstring(v) || ischar(v)
                    v = str2double(v);
                end
            else
                v = nan;
            end
        end

        function scale = columnScale(col, capRatio)
            switch col
                case {'productivity_op_per_h', 'speed_kmh', 'lift_speed_ms'}
                    scale = 0.35 + 0.65 * capRatio;
                case {'reliability_index', 'operability_index'}
                    scale = 1 + 0.08 * (capRatio - 1);
                otherwise
                    scale = capRatio;
            end
        end

        function vals = columnNumeric(tbl, col)
            if ~ismember(col, string(tbl.Properties.VariableNames))
                vals = nan(0, 1);
                return;
            end
            raw = tbl.(col);
            if istable(raw) || istimetable(raw)
                vals = nan(height(tbl), 1);
                return;
            end
            if isnumeric(raw)
                vals = double(raw(:));
            elseif iscell(raw)
                vals = cellfun(@(x) str2double(string(x)), raw);
            else
                vals = str2double(string(raw));
            end
            vals = vals(~isnan(vals));
        end
    end
end