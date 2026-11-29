classdef MachineProfile
    % MachineProfile — чтение JSON-профиля и валидация БД.
    properties
        data struct
        filePath (1,:) char = ''
    end

    methods
        function obj = MachineProfile(jsonPath)
            % MachineProfile(jsonPath) — загрузка профиля с диска.
            if nargin < 1 || strlength(string(jsonPath)) == 0
                error('MachineProfile:SpecifyJSON', 'Укажите путь к JSON-профилю.');
            end
            if ~isfile(jsonPath)
                error('MachineProfile:FileNotFound', 'Не найден профиль: %s', jsonPath);
            end
            raw = fileread(jsonPath);
            obj.data = jsondecode(raw);
            obj.filePath = char(jsonPath);
            obj.data = obj.normalizeProfileData(obj.data);
            obj.validateStructure();
        end

        function validateStructure(obj)
            must = {'machineType', 'displayName', 'targetFields', 'rankingFields', ...
                'filterRules', 'databaseRequiredColumns', 'extrapolation', ...
                'compareMetrics', 'modernization', 'plotLabels'};
            for i = 1:numel(must)
                f = must{i};
                if ~isfield(obj.data, f)
                    error('MachineProfile:MissingField', 'В профиле отсутствует поле: %s', f);
                end
            end
            if obj.data.extrapolation.nnMinRows ~= 50
                error('MachineProfile:nnMinRows', 'nnMinRows должен быть 50');
            end
            if numel(obj.data.targetFields) ~= 4
                error('MachineProfile:targets', 'Ожидается 4 целевых поля');
            end
        end

        function cols = requiredDatabaseColumns(obj)
            cols = string({obj.data.databaseRequiredColumns{:}});
        end

        function targets = defaultTargets(obj)
            % Структура целевых требований (включая budget_mln_rub).
            targets = struct();
            for i = 1:numel(obj.data.targetFields)
                tf = obj.data.targetFields(i);
                targets.(tf.column) = tf.default;
            end
        end

        function validateDatabaseColumns(obj, varNames)
            required = obj.requiredDatabaseColumns();
            missing = setdiff(required, string(varNames));
            if ~isempty(missing)
                error('MachineProfile:MissingColumns', ...
                    'В CSV нет столбцов: %s', strjoin(missing, ', '));
            end
        end

        function mode = extrapolationMode(obj, nRows)
            if nRows >= obj.data.extrapolation.nnMinRows
                mode = "nn";
            else
                mode = "linear";
            end
        end
    end

    methods (Access = private)
        function data = normalizeProfileData(~, data)
            % После jsondecode (R2025b) массивы объектов могут быть cell или struct-столбцы.
            arrayFields = {'targetFields', 'rankingFields', 'filterRules', ...
                'compareMetrics', 'modernization'};
            for i = 1:numel(arrayFields)
                f = arrayFields{i};
                if isfield(data, f)
                    data.(f) = nrtkk.MachineProfile.normalizeObjectArray(data.(f));
                end
            end
            if isfield(data, 'databaseRequiredColumns') && ~iscell(data.databaseRequiredColumns)
                data.databaseRequiredColumns = cellstr(string(data.databaseRequiredColumns));
            end
            ex = data.extrapolation;
            listFields = {'nnInputs', 'nnOutputs', 'geometryColumns', 'linearNumericColumns'};
            for i = 1:numel(listFields)
                lf = listFields{i};
                if isfield(ex, lf) && ~iscell(ex.(lf))
                    ex.(lf) = cellstr(string(ex.(lf)));
                end
            end
            data.extrapolation = ex;
        end
    end

    methods (Static)
        function arr = normalizeObjectArray(raw)
            if isempty(raw)
                arr = struct.empty(0, 1);
                return;
            end
            if iscell(raw)
                if ~all(cellfun(@isstruct, raw(:)))
                    error('MachineProfile:BadJSONArray', ...
                        'Ожидался cell из struct в JSON-массиве объектов.');
                end
                raw = raw(:);
                arr = nrtkk.MachineProfile.mergeCellStructs(raw);
                return;
            end
            if ~isstruct(raw)
                error('MachineProfile:BadJSONArray', ...
                    'Ожидался struct или cell в JSON-массиве объектов.');
            end
            if numel(raw) > 1
                arr = raw(:);
                return;
            end
            fn = fieldnames(raw);
            lens = cellfun(@(f) numel(raw.(f)), fn);
            if all(lens <= 1)
                arr = raw;
                return;
            end
            n = max(lens);
            arr(n) = struct();
            for k = 1:n
                for f = 1:numel(fn)
                    fname = fn{f};
                    val = raw.(fname);
                    if numel(val) < k
                        continue;
                    end
                    if iscell(val)
                        arr(k).(fname) = val{k};
                    else
                        arr(k).(fname) = val(k);
                    end
                end
            end
            arr = arr(:);
        end

        function arr = mergeCellStructs(cells)
            % Объекты JSON с разными ключами — vertcat нельзя, собираем по union полей.
            cells = cells(:);
            n = numel(cells);
            allFn = {};
            for k = 1:n
                allFn = [allFn; fieldnames(cells{k})]; %#ok<AGROW>
            end
            allFn = unique(allFn, 'stable');
            arr(n) = struct();
            for k = 1:n
                sk = cells{k};
                for f = 1:numel(allFn)
                    fname = allFn{f};
                    if isfield(sk, fname)
                        arr(k).(fname) = sk.(fname);
                    end
                end
            end
            arr = arr(:);
        end
    end
end