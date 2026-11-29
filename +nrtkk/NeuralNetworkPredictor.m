classdef NeuralNetworkPredictor < handle
    % NeuralNetworkPredictor — загрузка или передача обученной MLP и прогноз.
    % Модель: struct с полями xMu,xSig,tMu,tSig,W1,b1,W2,b2 (см. trainNNFromProfile).

    properties
        net
        isLoaded (1, 1) logical = false
    end

    methods
        function obj = NeuralNetworkPredictor()
            % Пустой конструктор.
        end

        function assignNet(obj, netStruct)
            % assignNet — передать struct сети без .mat-файла.
            if ~isstruct(netStruct) || ~isfield(netStruct, 'W1')
                error('NeuralNetworkPredictor:BadNet', ...
                    'Ожидается struct MLP с полем W1.');
            end
            obj.net = netStruct;
            obj.isLoaded = true;
        end

        function load(obj, modelFile)
            % load — загрузка из nn_model.mat (переменная net).
            if nargin < 2 || strlength(string(modelFile)) == 0
                error('NeuralNetworkPredictor:NoFile', ...
                    'Укажите файл модели или обучите через trainNNFromProfile.');
            end
            if ~isfile(modelFile)
                error('NeuralNetworkPredictor:NotFound', 'Не найден файл: %s', modelFile);
            end
            s = load(modelFile);
            if ~isfield(s, 'net')
                error('NeuralNetworkPredictor:NoVar', ...
                    'В файле нет переменной net.');
            end
            obj.assignNet(s.net);
        end

        function y = predict(obj, X)
            % predict — матрица N×F → N×K (столбцы по outputCols модели).
            if ~obj.isLoaded
                error('NeuralNetworkPredictor:NotLoaded', ...
                    'Модель не загружена. Обучите или вызовите assignNet.');
            end
            if isempty(X)
                y = [];
                return;
            end
            X = double(X);
            if isstruct(obj.net) && isfield(obj.net, 'W1')
                Xn = (X - obj.net.xMu) ./ obj.net.xSig;
                if isfield(obj.net, 'layout') && strcmp(obj.net.layout, 'standard_v2')
                    A1 = max(Xn * obj.net.W1 + repmat(obj.net.b1, size(Xn, 1), 1), 0);
                    y = (A1 * obj.net.W2 + repmat(obj.net.b2, size(Xn, 1), 1)) ...
                        .* obj.net.tSig + obj.net.tMu;
                else
                    A1 = max(Xn * obj.net.W1' + obj.net.b1', 0);
                    y = (A1 * obj.net.W2' + obj.net.b2') .* obj.net.tSig + obj.net.tMu;
                end
            elseif isa(obj.net, 'network')
                y = obj.net(X')';
            else
                error('NeuralNetworkPredictor:Format', 'Неизвестный формат модели.');
            end
        end
    end
end