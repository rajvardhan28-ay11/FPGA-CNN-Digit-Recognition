"""Re-evaluate supplied hexadecimal weights without retraining."""
from sklearn.datasets import load_digits
from sklearn.model_selection import train_test_split
from sklearn.metrics import confusion_matrix
import numpy as np
from reference import infer, image28, ROOT

data = load_digits()
_, ids = train_test_split(np.arange(len(data.target)),test_size=.2,
                          random_state=42,stratify=data.target)
truth = data.target[ids]
pred = np.array([infer(image28(data.images[i]))[-1].argmax() for i in ids])
print('Integer reference accuracy',sum(pred==truth),'/',len(ids))
print(confusion_matrix(truth,pred))
np.savetxt(ROOT/'reports'/'predictions.csv',np.column_stack([ids,truth,pred]),
           fmt='%d',delimiter=',',header='dataset_index,label,prediction',comments='')
