classdef RTTCDesignSystem < handle
    % RTTCDesignSystem - класс для подбора кандидатов и расчёта метрик.
    % Изменения относительно исходной версии:
    %   - стоимость в млн руб (cost_mln_rub, budget_mln_rub);
    %   - грузоподъёмность с пропусками (NaN) не отсекает кандидата,
    %     для ранжирования пропуски заполняются медианой;
    %   - runNNpredict больше не перезатирает модель случайными весами.
    properties
        database          table
        projectParameters struct
        weightsVec        double
        comparisonTable   table
        nnPredictor       % object implementing load/predict
    end
    methods
        function obj = RTTCDesignSystem(dbFile)
            if nargin < 1
                dbFile = 'stacker_database.csv';
            end
            if ~isfile(dbFile)
                error('Database file not found: %s', dbFile);
            end
            % Загрузка CSV в таблицу
            obj.database = readtable(dbFile);
            obj.weightsVec = [0.25,0.25,0.25,0.25]; % веса по умолчанию
            % Целевые требования из диссертации: 1800 кг, 8 ч, 2 млн руб, 58 с
            obj.projectParameters = struct('capacity_kg',1800, ...
                'autonomy_h',8, 'budget_mln_rub',2, 'cycle_time_s',58);
            obj.comparisonTable = table();
            obj.nnPredictor = NeuralNetworkPredictor();
        end

        function setProjectParameters(obj, params)
            % params - struct с полями: capacity_kg, autonomy_h,
            % budget_mln_rub, cycle_time_s
            fn = fieldnames(params);
            for i=1:numel(fn)
                obj.projectParameters.(fn{i}) = params.(fn{i});
            end
        end

        function setWeights(obj, w)
            if numel(w) ~= 4
                error('Weights vector must have 4 elements.');
            end
            obj.weightsVec = w(:)'/sum(w);
        end

        function performDesign(obj)
            % Фильтрация кандидатов по hard-constraints.
            params = obj.projectParameters;
            db = obj.database;

            % Пропуски грузоподъёмности (NaN) не отсекают кандидата
            capOK = isnan(db.capacity_kg) | (db.capacity_kg >= params.capacity_kg);
            mask = capOK & ...
                   (db.autonomy_h >= params.autonomy_h) & ...
                   (db.cost_mln_rub <= params.budget_mln_rub);
            candidates = db(mask, :);

            if isempty(candidates)
                warning(['No candidates after filtering. ' ...
                         'Relaxing cost constraint.']);
                mask = capOK & (db.cost_mln_rub <= params.budget_mln_rub*1.5);
                candidates = db(mask, :);
            end

            % Для ранжирования пропуски заполняем медианой по базе
            capC = candidates.capacity_kg;
            capC(isnan(capC)) = median(db.capacity_kg(~isnan(db.capacity_kg)));

            % Матрица признаков (capacity, autonomy, cost (inverse), cycle_time)
            X  = [capC, candidates.autonomy_h, ...
                  1./(candidates.cost_mln_rub+1), candidates.cycle_time_s];
            x0 = [params.capacity_kg, params.autonomy_h, ...
                  1./(params.budget_mln_rub+1), params.cycle_time_s];

            % Нормализация по интервалу [0,1] по каждому столбцу
            mins = min([X; x0], [], 1);
            maxs = max([X; x0], [], 1);
            denom = maxs - mins;
            denom(denom==0) = 1;
            Xn = (X - mins) ./ denom;
            x0n = (x0 - mins) ./ denom;

            % Взвешенное расстояние (манхэттен)
            d = sum(obj.weightsVec .* abs(Xn - x0n), 2);
            [~, ord] = sort(d);
            k = min(10, height(candidates));
            obj.comparisonTable = candidates(ord(1:k), :);
        end

        function t = getComparisonTable(obj)
            t = obj.comparisonTable;
        end

        function res = runNNpredict(obj, sensorDataFile)
            % Загружает данные измерений и возвращает предсказание
            % ОБУЧЕННОЙ модели. Вызов obj.nnPredictor.load() удален:
            % он перезатирал модель случайными весами перед каждым
            % прогнозом. Модель обучается скриптом trainNN.m и
            % загружается кнопкой "Загрузить модель" (nn_model.mat).
            if nargin < 2
                sensorDataFile = 'example_sensor_data.csv';
            end
            if ~isfile(sensorDataFile)
                error('Sensor data file not found: %s', sensorDataFile);
            end
            data = readmatrix(sensorDataFile);
            % Вход сети: производительность, скорость движения,
            % скорость подъема, стоимость (4 признака)
            if size(data,2) == 4
                X = data;
            else
                X = data(:, end-3:end);
            end
            pred = obj.nnPredictor.predict(X);
            res = pred;
        end
    end
end
