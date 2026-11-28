classdef NeuralNetworkPredictor < handle
    % NeuralNetworkPredictor - загрузка обученной MLP-модели и прогноз.
    % Модель создается скриптом trainNN.m и сохраняется в nn_model.mat
    % (переменная net - struct с полями xMu,xSig,tMu,tSig,W1,b1,W2,b2).
    % Заглушка со случайными весами исключена: без обученной модели
    % класс выдает ошибку.
    properties
        net       % struct обученной MLP или объект network (Deep Learning Toolbox)
        isLoaded = false
    end
    methods
        function obj = NeuralNetworkPredictor()
            % пустой конструктор
        end

        function load(obj, modelFile)
            % load - загрузка обученной модели из .mat-файла
            if nargin < 2 || isempty(modelFile)
                error(['Модель не выбрана. Обучите ее скриптом trainNN.m ' ...
                       'и загрузите файл nn_model.mat.']);
            end
            if ~isfile(modelFile)
                error('Model file not found: %s', modelFile);
            end
            s = load(modelFile);
            if ~isfield(s,'net')
                error('Model file does not contain variable "net"');
            end
            obj.net = s.net;
            obj.isLoaded = true;
        end

        function y = predict(obj, X)
            % predict - принимает матрицу N x F, возвращает N x 2
            % (время цикла, автономность) для собственной MLP,
            % либо N x 1 для network из Deep Learning Toolbox.
            if ~obj.isLoaded
                error(['Модель не загружена. Сначала обучите (trainNN.m) ' ...
                       'и загрузите ее (кнопка "Загрузить модель").']);
            end
            if isempty(X)
                y = [];
                return;
            end
            X = double(X);
            if isstruct(obj.net) && isfield(obj.net,'W1')
                % собственная MLP: стандартизация, ReLU, денормализация
                Xn = (X - obj.net.xMu) ./ obj.net.xSig;
                A1 = max(Xn * obj.net.W1' + obj.net.b1', 0);
                y  = (A1 * obj.net.W2' + obj.net.b2) .* obj.net.tSig + obj.net.tMu;
            elseif isa(obj.net,'network')
                % сеть из Deep Learning Toolbox
                y = obj.net(X')';
                y = y(:);
            else
                error('Неизвестный формат модели');
            end
        end
    end
end
