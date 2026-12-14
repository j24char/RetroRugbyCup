import { StyleSheet, View } from "react-native";
import { PixelButton } from "./PixelButton";
import { PixelText } from "./PixelText";

export interface OptionRowProps<T> {
  label: string;
  options: { value: T; label: string }[];
  value: T;
  onChange: (value: T) => void;
}

/** A label and a row of choices, one of which is selected. */
export function OptionRow<T>({
  label,
  options,
  value,
  onChange,
}: OptionRowProps<T>) {
  return (
    <View style={styles.row}>
      <PixelText style={styles.label}>{label}</PixelText>
      <View style={styles.options}>
        {options.map((option) => (
          <PixelButton
            key={option.label}
            label={option.label}
            small
            selected={option.value === value}
            onPress={() => onChange(option.value)}
          />
        ))}
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  row: { flexDirection: "row", alignItems: "center", gap: 12 },
  label: { width: 140 },
  options: { flexDirection: "row", gap: 8, flexWrap: "wrap" },
});
