% trainNN.m
% Обучает MLP на данных из таблицы 1 диссертации (stacker_database.csv)
% Вход:  производительность, скорость движения, скорость подъема, стоимость
% Выход: время цикла, автономность (векторный вход -> векторный выход)
% Качество оценивается автоматически методом скользящего контроля
% (leave-one-out, 10 прогонов) со сравнением с наивной моделью.

clear; clc;

db = readtable('stacker_database.csv');

% --- Признаки и цели (NaN в грузоподъемности заменяем медианой) ---
X = [db.productivity_op_per_h, db.speed_kmh, db.lift_speed_ms, db.cost_mln_rub];
T = [db.cycle_time_s, db.autonomy_h];
for j = 1:size(X,2)
    X(isnan(X(:,j)), j) = median(X(~isnan(X(:,j)), j));
end

m = size(X,1);
nHidden = 8; nEpochs = 3000; lr = 0.01;

%% ---------- Leave-one-out: честная оценка качества ----------
errs = zeros(m,2); baseErrs = zeros(m,2);   % baseErrs - наивный прогноз средним
for i = 1:m
    idx = true(m,1); idx(i) = false;
    neti = trainMLP(X(idx,:), T(idx,:), nHidden, nEpochs, lr, 0);
    p    = predictMLP(neti, X(i,:));
    errs(i,:)      = p(:)' - T(i,:);
    baseErrs(i,:)  = mean(T(idx,:),1) - T(i,:);  % что дала бы "тупая" модель
end
rmseNN   = sqrt(mean(errs.^2,1));
rmseBase = sqrt(mean(baseErrs.^2,1));
fprintf('Leave-one-out RMSE:\n');
fprintf('  время цикла,  с:  сеть %6.2f   (наивная модель %6.2f)\n', ...
        rmseNN(1), rmseBase(1));
fprintf('  автономность, ч:  сеть %6.2f   (наивная модель %6.2f)\n', ...
        rmseNN(2), rmseBase(2));

%% ---------- Финальная модель на всех данных ----------
net = trainMLP(X, T, nHidden, nEpochs, lr, 0);
save('nn_model.mat', 'net');

% Прогон на тех же строках - только для демонстрации,
% НЕ для оценки качества!
P = predictMLP(net, X);
fprintf('\nФинальная модель (обучена на всех %d строках):\n', m);
fprintf('  %-28s %8s %8s %9s %9s\n', ...
        'Модель','цикл,с','прогноз','автон.,ч','прогноз');
names = db.name;
for i = 1:m
    fprintf('  %-28s %8.0f %8.1f %9.0f %9.1f\n', ...
            names{i}, T(i,1), P(i,1), T(i,2), P(i,2));
end

%% ================== ЛОКАЛЬНЫЕ ФУНКЦИИ ==================
function net = trainMLP(Xtr, Ttr, h, epochs, lr, seed)
    % Стандартизация - иначе обучение на этих данных расходится
    net.xMu = mean(Xtr,1);  net.xSig = std(Xtr,0,1);  net.xSig(net.xSig==0) = 1;
    net.tMu = mean(Ttr,1);  net.tSig = std(Ttr,0,1);  net.tSig(net.tSig==0) = 1;
    Xn = (Xtr - net.xMu) ./ net.xSig;
    Tn = (Ttr - net.tMu) ./ net.tSig;

    rng(seed);
    n = size(Xn,2);  m = size(Xn,1);
    W1 = randn(h,n)*sqrt(2/n);              b1 = zeros(h,1);
    W2 = randn(size(Tn,2),h)*sqrt(2/h);     b2 = zeros(size(Tn,2),1);

    for e = 1:epochs
        % прямой проход
        Z1 = Xn*W1' + b1';          A1 = max(Z1,0);
        Yn = A1*W2' + b2;
        % обратный проход (MSE)
        dY  = 2*(Yn - Tn)/m;
        dW2 = dY'*A1;               db2 = sum(dY,1)';
        dZ1 = (dY*W2) .* (Z1>0);
        dW1 = dZ1'*Xn;              db1 = sum(dZ1,1)';
        W2 = W2 - lr*dW2;  b2 = b2 - lr*db2;
        W1 = W1 - lr*dW1;  b1 = b1 - lr*db1;
    end
    net.W1 = W1; net.b1 = b1; net.W2 = W2; net.b2 = b2;
end

function Y = predictMLP(net, X)
    Xn = (X - net.xMu) ./ net.xSig;
    A1 = max(Xn*net.W1' + net.b1', 0);
    Yn = A1*net.W2' + net.b2;
    Y  = Yn .* net.tSig + net.tMu;
end
