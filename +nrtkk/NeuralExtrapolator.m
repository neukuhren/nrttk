classdef NeuralExtrapolator
    % NeuralExtrapolator — экстраполяция нового ТС при n >= nnMinRows (режим НН).

    methods (Static)
        function newRow = extrapolate(analog, targets, profile, database, predictor)
            arguments
                analog (1, 1) struct
                targets (1, 1) struct
                profile (1, 1) nrtkk.MachineProfile
                database table
                predictor (1, 1) nrtkk.NeuralNetworkPredictor
            end

            newRow = analog;
            capA = nrtkk.LinearExtrapolator.getField(analog, 'capacity_kg');
            capT = targets.capacity_kg;
            if isnan(capA) || capA <= 0
                capA = median(nrtkk.LinearExtrapolator.columnNumeric(database, 'capacity_kg'));
            end
            ratio = capT / capA;

            inpCols = string({profile.data.extrapolation.nnInputs{:}});
            xRow = nan(1, numel(inpCols));
            for k = 1:numel(inpCols)
                col = inpCols(k);
                if isfield(targets, col)
                    xRow(k) = double(targets.(col));
                else
                    v = nrtkk.LinearExtrapolator.getField(analog, col);
                    if isnan(v)
                        v = median(nrtkk.LinearExtrapolator.columnNumeric(database, col));
                    end
                    xRow(k) = v;
                end
            end
            % Грузоподъёмность нового ТС — из требований
            if ismember("capacity_kg", inpCols)
                xRow(inpCols == "capacity_kg") = capT;
            end

            yPred = predictor.predict(xRow);
            outCols = string({profile.data.extrapolation.nnOutputs{:}});
            for k = 1:numel(outCols)
                col = outCols(k);
                newRow.(col) = yPred(k);
            end

            % Жёсткие ограничения из требований пользователя
            newRow.capacity_kg = capT;
            if isfield(targets, 'autonomy_h')
                newRow.autonomy_h = targets.autonomy_h;
                if ismember("autonomy_h", inpCols)
                    xRow(inpCols == "autonomy_h") = targets.autonomy_h;
                end
            end
            if isfield(targets, 'cycle_time_s')
                newRow.cycle_time_s = targets.cycle_time_s;
            end
            if isfield(targets, 'budget_mln_rub')
                newRow.cost_mln_rub = min( ...
                    nrtkk.LinearExtrapolator.getField(newRow, 'cost_mln_rub'), ...
                    targets.budget_mln_rub);
            end

            % Остальные числовые поля — линейное масштабирование как в LinearExtrapolator
            linCols = string({profile.data.extrapolation.linearNumericColumns{:}});
            for k = 1:numel(linCols)
                col = linCols(k);
                if ismember(col, [inpCols, outCols, "capacity_kg"])
                    continue;
                end
                vA = nrtkk.LinearExtrapolator.getField(analog, col);
                if isnan(vA)
                    vA = median(nrtkk.LinearExtrapolator.columnNumeric(database, col));
                end
                scale = nrtkk.LinearExtrapolator.columnScale(col, ratio);
                newRow.(col) = vA * scale;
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
            newRow.source = 'экстраполяция (режим НН)';
        end
    end
end