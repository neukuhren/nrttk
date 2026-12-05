classdef NRTKKDesignSystem < handle
    % NRTKKDesignSystem — ранжирование кандидатов и экстраполяция нового ТС.
    properties
        database table
        profile nrtkk.MachineProfile
        targets struct
        candidates table
        lastResult nrtkk.DesignResult
        nnPredictor nrtkk.NeuralNetworkPredictor
        nnDiagnostics struct
        extrapolationModeActive (1,:) char = 'linear'
    end

    methods
        function obj = NRTKKDesignSystem(dbFile, profileOrPath, varargin)
            if nargin < 1 || strlength(string(dbFile)) == 0
                dbFile = fullfile(fileparts(mfilename('fullpath')), '..', ...
                    'data', 'stacker_database.csv');
            end
            if nargin < 2
                profilePath = fullfile(fileparts(mfilename('fullpath')), '..', ...
                    'profiles', 'stacker.json');
                obj.profile = nrtkk.MachineProfile(profilePath);
            elseif isa(profileOrPath, 'nrtkk.MachineProfile')
                obj.profile = profileOrPath;
            else
                obj.profile = nrtkk.MachineProfile(profileOrPath);
            end
            obj.nnPredictor = nrtkk.NeuralNetworkPredictor();
            obj.nnDiagnostics = struct();
            obj.targets = obj.profile.defaultTargets();
            obj.candidates = table();
            obj.lastResult = nrtkk.DesignResult();
            obj.loadDatabase(dbFile, varargin{:});
        end

        function loadDatabase(obj, dbFile, varargin)
            % loadDatabase — чтение CSV; при n>=nnMinRows автоматическое обучение MLP.
            if ~isfile(dbFile)
                error('NRTKKDesignSystem:NoDB', 'Не найдена БД: %s', dbFile);
            end
            opts = detectImportOptions(dbFile, 'Delimiter', ',');
            opts.VariableNamingRule = 'preserve';
            obj.database = readtable(dbFile, opts);
            obj.profile.validateDatabaseColumns(obj.database.Properties.VariableNames);

            p = inputParser;
            addParameter(p, 'nHidden', 8, @isnumeric);
            addParameter(p, 'nEpochs', 3000, @isnumeric);
            addParameter(p, 'lr', 0.01, @isnumeric);
            addParameter(p, 'seed', 0, @isnumeric);
            addParameter(p, 'runLOO', false, @islogical);
            parse(p, varargin{:});

            nRows = height(obj.database);
            if obj.profile.extrapolationMode(nRows) == "nn"
                tr = nrtkk.trainNNFromProfile(obj.database, obj.profile, ...
                    'nHidden', p.Results.nHidden, ...
                    'nEpochs', p.Results.nEpochs, ...
                    'lr', p.Results.lr, ...
                    'seed', p.Results.seed, ...
                    'runLOO', p.Results.runLOO);
                obj.nnPredictor.assignNet(tr.net);
                obj.nnDiagnostics = tr.diagnostics;
                obj.extrapolationModeActive = 'nn';
            else
                obj.nnPredictor = nrtkk.NeuralNetworkPredictor();
                obj.nnDiagnostics = struct();
                obj.extrapolationModeActive = 'linear';
            end
        end

        function setTargets(obj, targets)
            fn = fieldnames(targets);
            for i = 1:numel(fn)
                obj.targets.(fn{i}) = targets.(fn{i});
            end
        end

        function performDesign(obj)
            db = obj.database;
            targets = obj.targets;
            mask = true(height(db), 1);

            rules = obj.profile.data.filterRules;
            for i = 1:numel(rules)
                rule = rules(i);
                col = rule.column;
                tField = rule.targetField;
                if ~ismember(col, db.Properties.VariableNames)
                    error('NRTKKDesignSystem:FilterCol', 'Нет столбца фильтра: %s', col);
                end
                colVals = nrtkk.NRTKKDesignSystem.toNumeric(db.(col));
                tVal = targets.(tField);
                switch rule.op
                    case ">="
                        if strcmp(col, 'capacity_kg')
                            ok = isnan(colVals) | (colVals >= tVal);
                        else
                            ok = colVals >= tVal;
                        end
                    case "<="
                        ok = isnan(colVals) | (colVals <= tVal);
                    otherwise
                        error('NRTKKDesignSystem:FilterOp', 'Неизвестная операция: %s', rule.op);
                end
                mask = mask & ok;
            end

            candidates = db(mask, :);
            if isempty(candidates)
                warning('NRTKKDesignSystem:NoCandidates', ...
                    'Нет кандидатов после фильтров — ослабляем ограничение по стоимости.');
                cost = nrtkk.NRTKKDesignSystem.toNumeric(db.cost_mln_rub);
                cap = nrtkk.NRTKKDesignSystem.toNumeric(db.capacity_kg);
                capOK = isnan(cap) | (cap >= targets.capacity_kg);
                mask = capOK & (isnan(cost) | (cost <= targets.budget_mln_rub * 1.5));
                candidates = db(mask, :);
            end

            if isempty(candidates)
                error('NRTKKDesignSystem:Empty', 'Кандидаты не найдены.');
            end

            d = nrtkk.NRTKKDesignSystem.rankingDistances(candidates, targets, obj.profile);
            [~, ord] = sort(d);
            k = min(10, height(candidates));
            obj.candidates = candidates(ord(1:k), :);
        end

        function res = extrapolateNewMachine(obj, analogRow, targets)
            if nargin < 3
                targets = obj.targets;
            end
            analog = nrtkk.NRTKKDesignSystem.rowToStruct(analogRow);
            if strcmp(obj.extrapolationModeActive, 'nn') && obj.nnPredictor.isLoaded
                newRow = nrtkk.NeuralExtrapolator.extrapolate( ...
                    analog, targets, obj.profile, obj.database, obj.nnPredictor);
                modeStr = 'nn';
            else
                newRow = nrtkk.LinearExtrapolator.extrapolate( ...
                    analog, targets, obj.profile, obj.database);
                modeStr = obj.extrapolationModeActive;
            end
            imp = nrtkk.NRTKKDesignSystem.improvements(analog, newRow, obj.profile);
            res = nrtkk.DesignResult(newRow, analog, imp, modeStr);
            obj.lastResult = res;
        end

        function tbl = getCandidates(obj)
            tbl = obj.candidates;
        end
    end

    methods (Static)
        function d = rankingDistances(candidates, targets, profile)
            rf = profile.data.rankingFields;
            n = height(candidates);
            d = zeros(n, 1);
            for i = 1:numel(rf)
                col = rf(i).column;
                w = double(nrtkk.NRTKKDesignSystem.scalarFirst(rf(i).weight));
                cvals = nrtkk.NRTKKDesignSystem.toNumeric(candidates.(col));
                cvals(isnan(cvals)) = median(cvals, 'omitnan');
                if isfield(rf(i), 'inverseCost') && nrtkk.NRTKKDesignSystem.flagTrue(rf(i).inverseCost)
                    cvals = 1 ./ (cvals + 1);
                    tval = 1 / (targets.budget_mln_rub + 1);
                elseif isfield(rf(i), 'inverse') && nrtkk.NRTKKDesignSystem.flagTrue(rf(i).inverse)
                    tname = col;
                    if strcmp(col, 'cost_mln_rub')
                        tname = 'budget_mln_rub';
                    end
                    if isfield(targets, tname)
                        tval = targets.(tname);
                    else
                        tval = median(cvals, 'omitnan');
                    end
                else
                    tname = col;
                    if strcmp(col, 'cost_mln_rub')
                        tname = 'budget_mln_rub';
                    end
                    if isfield(targets, tname)
                        tval = targets.(tname);
                    else
                        tval = median(cvals, 'omitnan');
                    end
                end
                mins = min([cvals; tval]);
                maxs = max([cvals; tval]);
                denom = maxs - mins;
                if denom == 0
                    denom = 1;
                end
                cn = (cvals - mins) ./ denom;
                t0 = (tval - mins) ./ denom;
                d = d + w * abs(cn - t0);
            end
        end

        function tf = flagTrue(v)
            if isempty(v)
                tf = false;
                return;
            end
            if islogical(v)
                tf = logical(v(1));
                return;
            end
            if isnumeric(v)
                tf = v(1) ~= 0;
                return;
            end
            if isstring(v) || ischar(v)
                s = lower(strtrim(string(v(1))));
                tf = (s == "true") || (s == "1");
                return;
            end
            if iscell(v)
                tf = nrtkk.NRTKKDesignSystem.flagTrue(v{1});
                return;
            end
            tf = false;
        end

        function x = scalarFirst(v)
            if isempty(v)
                x = v;
                return;
            end
            if iscell(v)
                x = v{1};
                return;
            end
            x = v(1);
        end

        function vals = toNumeric(col)
            if isnumeric(col)
                vals = double(col);
                return;
            end
            if iscell(col)
                vals = cellfun(@(x) str2double(string(x)), col);
                return;
            end
            vals = str2double(string(col));
        end

        function s = rowToStruct(row)
            s = struct();
            if height(row) > 1
                row = row(1, :);
            end
            vars = row.Properties.VariableNames;
            for i = 1:numel(vars)
                v = row.(vars{i});
                if istable(v)
                    continue;
                end
                if iscell(v)
                    s.(vars{i}) = v{1};
                else
                    s.(vars{i}) = v(1);
                end
            end
        end

        function imp = improvements(analog, newMachine, profile)
            imp = struct();
            metrics = profile.data.compareMetrics;
            for i = 1:numel(metrics)
                col = metrics(i).column;
                a = nrtkk.LinearExtrapolator.getField(analog, col);
                n = nrtkk.LinearExtrapolator.getField(newMachine, col);
                higher = ~ismember(col, {'cycle_time_s', 'cost_mln_rub'});
                imp.(col) = nrtkk.DesignResult.computeImprovement(a, n, higher);
            end
        end

        function d = targetFieldsDistance(machine, targets)
            % Суммарная нормированная дистанция newMachine к 4 целевым полям GUI.
            pairs = { ...
                'capacity_kg', 'capacity_kg'; ...
                'autonomy_h', 'autonomy_h'; ...
                'cycle_time_s', 'cycle_time_s'; ...
                'cost_mln_rub', 'budget_mln_rub' ...
            };
            d = 0;
            for i = 1:size(pairs, 1)
                mCol = pairs{i, 1};
                tCol = pairs{i, 2};
                v = nrtkk.LinearExtrapolator.getField(machine, mCol);
                if ~isfield(targets, tCol)
                    continue;
                end
                tval = double(targets.(tCol));
                if isnan(v)
                    v = tval;
                end
                mins = min(v, tval);
                maxs = max(v, tval);
                denom = maxs - mins;
                if denom == 0
                    denom = 1;
                end
                vn = (v - mins) ./ denom;
                t0 = (tval - mins) ./ denom;
                d = d + abs(vn - t0);
            end
        end
    end
end