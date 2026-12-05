function ids = recommendModernization(designResult, profile, targets, varargin)
% recommendModernization — жадный подбор до 2 мер по улучшению близости к целям.
%
% Оценивается nrtkk.NRTKKDesignSystem.targetFieldsDistance(newMachine, targets).
% Возвращает cellstr id мер; чекбоксы отмечаются без applyModernization до «Применить».

    p = inputParser;
    addParameter(p, 'maxCount', 2, @(x) isnumeric(x) && x >= 1);
    parse(p, varargin{:});
    maxCount = round(p.Results.maxCount);

    if nargin < 3 || isempty(targets)
        error('recommendModernization:NoTargets', ...
            'Нужна структура targets (st.sys.targets).');
    end

    baseScore = nrtkk.NRTKKDesignSystem.targetFieldsDistance( ...
        designResult.newMachine, targets);
    mods = profile.data.modernization;
    nMod = numel(mods);
    gain = zeros(nMod, 1);
    for i = 1:nMod
        trial = nrtkk.applyModernization(designResult, profile, {mods(i).id});
        score = nrtkk.NRTKKDesignSystem.targetFieldsDistance(trial.newMachine, targets);
        gain(i) = baseScore - score;
    end

    [~, ord] = sort(gain, 'descend');
    ids = {};
    for k = 1:min(maxCount, nMod)
        idx = ord(k);
        if gain(idx) > 0
            ids{end + 1} = char(mods(idx).id); %#ok<AGROW>
        end
    end
end