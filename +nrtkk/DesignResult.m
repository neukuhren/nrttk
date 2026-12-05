classdef DesignResult
    % DesignResult — новое ТС, аналог и проценты улучшения по compareMetrics.
    properties
        newMachine struct
        analog struct
        improvementPercent struct
        extrapolationMode (1,:) char = 'linear'
    end

    methods
        function obj = DesignResult(newMachine, analog, improvementPercent, extrapolationMode)
            if nargin < 1
                newMachine = struct();
            end
            if nargin < 2
                analog = struct();
            end
            if nargin < 3
                improvementPercent = struct();
            end
            if nargin < 4
                extrapolationMode = 'linear';
            end
            obj.newMachine = newMachine;
            obj.analog = analog;
            obj.improvementPercent = improvementPercent;
            obj.extrapolationMode = char(extrapolationMode);
        end

        function t = toComparisonTable(obj, profile)
            % Таблица «метрика / аналог / новое ТС / улучшение, %».
            metrics = profile.data.compareMetrics;
            labels = strings(numel(metrics), 1);
            analogVals = nan(numel(metrics), 1);
            newVals = nan(numel(metrics), 1);
            pct = nan(numel(metrics), 1);
            for i = 1:numel(metrics)
                col = metrics(i).column;
                labels(i) = string(metrics(i).labelRu);
                if isfield(obj.analog, col)
                    analogVals(i) = obj.analog.(col);
                end
                if isfield(obj.newMachine, col)
                    newVals(i) = obj.newMachine.(col);
                end
                if isfield(obj.improvementPercent, col)
                    pct(i) = obj.improvementPercent.(col);
                end
            end
            vn = nrtkk.DesignResult.comparisonTableVariableNames();
            t = table(labels, analogVals, newVals, pct, 'VariableNames', vn);
        end
    end

    methods (Static)
        function vn = comparisonTableVariableNames()
            vn = {'Метрика', 'Аналог', 'НовоеТС', 'Улучшение_проц'};
        end

        function colnames = comparisonTableColumnLabels()
            colnames = {'Метрика', 'Аналог', 'Новое ТС', 'Улучшение, %'};
        end

        function pct = computeImprovement(analogVal, newVal, higherIsBetter)
            if isnan(analogVal) || isnan(newVal) || analogVal == 0
                pct = 0;
                return;
            end
            if higherIsBetter
                pct = (newVal - analogVal) / abs(analogVal) * 100;
            else
                pct = (analogVal - newVal) / abs(analogVal) * 100;
            end
        end
    end
end