import {codegenNativeComponent, type CodegenTypes, type ViewProps} from 'react-native';

export interface NativeProps extends ViewProps {
  name: string;
  size?: CodegenTypes.WithDefault<CodegenTypes.Double, 18>;
  weight?: string;
  tint?: string;
}

export default codegenNativeComponent<NativeProps>('FerrySymbol');
