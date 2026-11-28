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
end